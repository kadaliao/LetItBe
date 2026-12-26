import Photos
import SwiftUI
import UniformTypeIdentifiers

struct ShareView: View {
    let line: Line

    @Environment(LumpDirector.self) private var director
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private enum SaveState: Equatable {
        case idle
        case saving
        case saved
        case denied
        case failed
    }

    private struct Recipe: Equatable {
        var format: ShareFormat
        var includesCode: Bool
        var isDark: Bool
    }

    @AppStorage("share_format") private var format: ShareFormat = .portrait
    @AppStorage("share_code") private var includesCode = false
    @State private var image: UIImage?
    @State private var renderFailed = false
    @State private var saveState: SaveState = .idle

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                preview
                options
                actions
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.floor.color)
            .navigationTitle("line_share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.floor.color, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common_done") { dismiss() }
                        .accessibilityIdentifier("sheet_done")
                }
            }
        }
        .tint(palette.ink.color)
        .task(id: Recipe(format: format, includesCode: includesCode, isDark: scheme == .dark)) { await render() }
        .sensoryFeedback(.success, trigger: saveState) { _, new in new == .saved }
    }

    private var preview: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 22, y: 12)
                    .accessibilityLabel(Text(line.text))
                    .accessibilityIdentifier("share_preview")
            } else if renderFailed {
                Text("share_error_render").foregroundStyle(palette.inkSoft.color)
            } else {
                ProgressView().tint(palette.ink.color)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
    }

    private var options: some View {
        HStack {
            Picker("share_format", selection: $format) {
                ForEach(ShareFormat.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 170)
            Spacer()
            Toggle("share_code", isOn: $includesCode)
                .font(.subheadline)
                .foregroundStyle(palette.ink.color)
                .tint(palette.clayDeep.color)
                .fixedSize()
                .accessibilityIdentifier("share_code")
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: save) {
                    switch saveState {
                    case .saving: ProgressView().tint(palette.ink.color)
                    case .saved: Label("share_saved", systemImage: "checkmark")
                    default: Text("share_save")
                    }
                }
                .buttonStyle(SoftButtonStyle(fillsWidth: true))
                .disabled(image == nil || saveState == .saving || saveState == .saved)
                .accessibilityIdentifier("share_save")

                if let image {
                    let item = SharedPicture(image: image)
                    ShareLink(item: item, preview: SharePreview(Text(line.text), image: Image(uiImage: image))) {
                        Text("share_send")
                    }
                    .buttonStyle(InkButtonStyle(fillsWidth: true))
                    .accessibilityIdentifier("share_send")
                }
            }
            if saveState == .denied {
                Button("share_error_permission") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .font(.footnote)
                .underline()
            } else if saveState == .failed {
                Text("share_error_save").font(.footnote).foregroundStyle(palette.inkSoft.color)
            }
        }
    }

    private func render() async {
        guard let renderer = director.renderer else {
            renderFailed = true
            return
        }
        let rendered = await ShareImage.render(
            line: line, isDark: scheme == .dark, format: format, includesCode: includesCode, renderer: renderer
        )
        guard !Task.isCancelled else { return }
        image = rendered
        renderFailed = rendered == nil
        saveState = .idle
    }

    private func save() {
        guard let data = image?.pngData() else { return }
        saveState = .saving
        Task { saveState = await Self.addToLibrary(data) }
    }

    private nonisolated static func addToLibrary(_ data: Data) async -> SaveState {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

private struct SharedPicture: Transferable {
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.image.pngData() ?? Data() }
            .suggestedFileName("let-it-be.png")
    }
}
