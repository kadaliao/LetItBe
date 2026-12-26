import Foundation

/// 句子能看懂的时间。只读系统时钟，不记录用户什么时候来过。
enum Moment: String, Codable, CaseIterable, Sendable {
    case lateNight
    case morning
    case workday
    case evening
    case monday
    case friday
    case sundayNight
    case weekend
    case yearEnd

    static func active(at date: Date = .now, calendar: Calendar = .current) -> Set<Moment> {
        let parts = calendar.dateComponents([.month, .day, .hour, .weekday], from: date)
        guard let hour = parts.hour, let weekday = parts.weekday, let month = parts.month, let day = parts.day else {
            return []
        }
        let isSunday = weekday == 1
        let isSaturday = weekday == 7
        let isWeekday = !isSunday && !isSaturday

        var moments: Set<Moment> = []
        if hour >= 23 || hour < 5 { moments.insert(.lateNight) }
        if (5..<11).contains(hour) { moments.insert(.morning) }
        if (18..<23).contains(hour) { moments.insert(.evening) }
        if isWeekday, (10..<18).contains(hour) { moments.insert(.workday) }
        if weekday == 2, (5..<18).contains(hour) { moments.insert(.monday) }
        if weekday == 6, (12..<23).contains(hour) { moments.insert(.friday) }
        if isSunday, hour >= 17 { moments.insert(.sundayNight) }
        if (isSaturday && (5..<23).contains(hour)) || (isSunday && (5..<17).contains(hour)) { moments.insert(.weekend) }
        if (month == 12 && day >= 20) || (month == 1 && day <= 5) { moments.insert(.yearEnd) }
        return moments
    }
}
