import AVFoundation
import MediaPlayer
import SwiftUI

enum AmbientSound: String, CaseIterable, Identifiable, Sendable {
    case rain
    case sea
    case fan
    case hush

    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .rain: "sound_rain"
        case .sea: "sound_sea"
        case .fan: "sound_fan"
        case .hush: "sound_hush"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .rain: "sound_rain_summary"
        case .sea: "sound_sea_summary"
        case .fan: "sound_fan_summary"
        case .hush: "sound_hush_summary"
        }
    }
}

/// 循环播放一段环境音。锁屏后继续响，到点慢慢淡出。
@MainActor
@Observable
final class SoundPlayer {
    private(set) var playing: AmbientSound?
    private(set) var stopsAt: Date?
    private(set) var failed = false

    /// 多少分钟后停，nil 表示不停
    var timerMinutes: Int? = 30 {
        didSet { if playing != nil { scheduleStop() } }
    }

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var node: AVAudioPlayerNode?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var stopTask: Task<Void, Never>?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var hasRemoteCommands = false

    func toggle(_ sound: AmbientSound) {
        if playing == sound { stop() } else { play(sound) }
    }

    func play(_ sound: AmbientSound) {
        failed = false
        playing = sound
        scheduleStop()
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            let buffer = await Self.loadBuffer(sound)
            guard !Task.isCancelled, let self, self.playing == sound else { return }
            guard let buffer else { return self.fail() }
            self.start(buffer.value, sound: sound)
        }
    }

    func stop(fade: TimeInterval = 0.8) {
        loadTask?.cancel()
        stopTask?.cancel()
        playing = nil
        stopsAt = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        guard let node else { return }
        self.node = nil
        ramp(node, to: 0, over: fade) { [weak self] in
            self?.detach(node)
            guard let self, self.playing == nil else { return }
            self.engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // MARK: - 播放

    private struct Loaded: @unchecked Sendable {
        let value: AVAudioPCMBuffer
    }

    private nonisolated static func loadBuffer(_ sound: AmbientSound) async -> Loaded? {
        guard let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "m4a"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else { return nil }
        return Loaded(value: buffer)
    }

    private func start(_ buffer: AVAudioPCMBuffer, sound: AmbientSound) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let outgoing = node
            let incoming = AVAudioPlayerNode()
            engine.attach(incoming)
            engine.connect(incoming, to: engine.mainMixerNode, format: buffer.format)
            if !engine.isRunning { try engine.start() }
            incoming.volume = 0
            incoming.scheduleBuffer(buffer, at: nil, options: .loops)
            incoming.play()
            node = incoming
            // 两段声音交叠着换，不会突然断一下
            if let outgoing {
                let previous = outgoing.volume
                Task { [weak self] in
                    for step in 1...20 {
                        try? await Task.sleep(for: .milliseconds(60))
                        outgoing.volume = previous * (1 - Float(step) / 20)
                    }
                    self?.detach(outgoing)
                }
            }
            ramp(incoming, to: 1, over: 1.6)
            observeSystem()
            updateNowPlaying(sound)
        } catch {
            fail()
        }
    }

    private func fail() {
        failed = true
        playing = nil
        stopsAt = nil
        stopTask?.cancel()
    }

    private func detach(_ node: AVAudioPlayerNode) {
        node.stop()
        engine.detach(node)
    }

    private func ramp(_ node: AVAudioPlayerNode, to target: Float, over seconds: TimeInterval, then: (@MainActor () -> Void)? = nil) {
        fadeTask?.cancel()
        let origin = node.volume
        let steps = max(1, Int(seconds / 0.04))
        fadeTask = Task {
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(40))
                if Task.isCancelled && then == nil { return }
                node.volume = origin + (target - origin) * Float(step) / Float(steps)
            }
            then?()
        }
    }

    // MARK: - 定时

    private func scheduleStop() {
        stopTask?.cancel()
        guard let timerMinutes else {
            stopsAt = nil
            return
        }
        let end = Date.now.addingTimeInterval(TimeInterval(timerMinutes * 60))
        stopsAt = end
        stopTask = Task { [weak self] in
            // 最后二十秒慢慢淡出，睡着的人不会被安静吵醒
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow - 20)))
            guard !Task.isCancelled else { return }
            self?.stop(fade: 20)
        }
    }

    // MARK: - 系统

    private func observeSystem() {
        if observers.isEmpty {
            let center = NotificationCenter.default
            observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
                let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init) ?? []
                MainActor.assumeIsolated { self?.handleInterruption(type, shouldResume: options.contains(.shouldResume)) }
            })
            // 拔掉耳机就停，别在办公室外放雨声
            observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
                guard reason == .oldDeviceUnavailable else { return }
                MainActor.assumeIsolated { self?.stop() }
            })
        }
        if !hasRemoteCommands {
            hasRemoteCommands = true
            let commands = MPRemoteCommandCenter.shared()
            for command in [commands.pauseCommand, commands.stopCommand, commands.togglePlayPauseCommand] {
                command.addTarget { [weak self] _ in
                    Task { @MainActor in self?.stop() }
                    return .success
                }
            }
        }
    }

    private func handleInterruption(_ type: AVAudioSession.InterruptionType?, shouldResume: Bool) {
        guard let playing else { return }
        switch type {
        case .ended where shouldResume:
            play(playing)
        case .ended:
            stop()
        default:
            break
        }
    }

    private func updateNowPlaying(_ sound: AmbientSound) {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: String(localized: sound.name),
            MPMediaItemPropertyArtist: String(localized: "app_name"),
            MPNowPlayingInfoPropertyIsLiveStream: true
        ]
    }
}
