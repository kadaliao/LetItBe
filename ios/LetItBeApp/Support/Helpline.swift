import Foundation

/// 需要真人的时候打给谁。号码按设备地区给，没有收录的地区指向国际目录。
struct Helpline: Equatable, Sendable {
    let number: String?
    let url: URL

    static func forRegion(_ region: String?) -> Helpline {
        let numbers = [
            "CN": "12356", "HK": "18111", "TW": "1925", "SG": "1771",
            "US": "988", "CA": "988", "GB": "116123", "IE": "116123",
            "AU": "131114", "NZ": "1737"
        ]
        if let region, let number = numbers[region], let url = URL(string: "tel:\(number)") {
            return Helpline(number: number, url: url)
        }
        return Helpline(number: nil, url: URL(string: "https://findahelpline.com")!)
    }

    static var local: Helpline { forRegion(Locale.current.region?.identifier) }

    var label: String {
        if let number { return String(localized: "helpline_call \(number)") }
        return String(localized: "helpline_find")
    }
}

/// 只在设备上、只在扔掉的那一刻看一眼。写的内容不保存，判断结果也不保存。
enum SafetyNet {
    private static let phrases = [
        "不想活", "活不下去", "自杀", "自殺", "想死", "去死算了", "死了算了", "结束生命", "結束生命", "伤害自己", "傷害自己", "自残", "自殘", "割腕", "轻生", "輕生",
        "kill myself", "killing myself", "end my life", "want to die", "wanna die", "suicide", "suicidal", "hurt myself", "harm myself", "self harm", "self-harm", "don't want to live", "dont want to live"
    ]
    /// 「想死你了」是想念，不是求救
    private static let idioms = ["想死你", "想死我了", "想死妳"]

    static func needsHuman(_ text: String) -> Bool {
        var haystack = text.lowercased().replacingOccurrences(of: "’", with: "'")
        for idiom in idioms { haystack = haystack.replacingOccurrences(of: idiom, with: "") }
        return phrases.contains { haystack.contains($0) }
    }
}
