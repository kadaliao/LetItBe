import Foundation

/// 小组件什么时候换句、换哪句。结果只由时间和戳了几下决定，重新加载不会乱跳。
enum WidgetSchedule {
    static let blockHours = 3
    static let blockCount = 8

    /// 当前时刻，以及之后每个整块的开始。
    static func dates(from now: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: now)
        let hour = calendar.component(.hour, from: now)
        let firstBlock = hour / blockHours + 1
        let upcoming = (0..<(blockCount - 1)).compactMap {
            calendar.date(byAdding: .hour, value: (firstBlock + $0) * blockHours, to: start)
        }
        return [now] + upcoming.filter { $0 > now }
    }

    static func line(at date: Date, mood: Mood, offset: Int, library: LineLibrary, calendar: Calendar = .current) -> Line? {
        let pool = library.lines(for: mood, during: Moment.active(at: date, calendar: calendar))
        guard !pool.isEmpty else { return nil }
        let day = Int((calendar.startOfDay(for: date).timeIntervalSince1970 / 86_400).rounded())
        let block = day * (24 / blockHours) + calendar.component(.hour, from: date) / blockHours
        // 与池子大小互质的步长，连着戳会把每一句都走到再重复
        var stride = 37 % pool.count
        while stride == 0 || greatestCommonDivisor(stride, pool.count) != 1 { stride += 1 }
        let index = (block &* 17 &+ max(0, offset) &* stride) % pool.count
        return pool[(index + pool.count) % pool.count]
    }

    private static func greatestCommonDivisor(_ a: Int, _ b: Int) -> Int {
        b == 0 ? a : greatestCommonDivisor(b, a % b)
    }
}
