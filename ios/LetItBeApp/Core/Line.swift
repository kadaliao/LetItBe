import Foundation

/// 一句话，加一句小声补充的。
struct Line: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let mood: Mood
    let text: String
    let aside: String
    var moment: Moment?
}

enum ContentLanguage: String, Sendable {
    case chinese = "zh"
    case english = "en"

    /// 跟随 App 实际使用的语言，而不是系统语言。
    static var current: ContentLanguage {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        return preferred.hasPrefix("zh") ? .chinese : .english
    }
}

/// 内容文件里的一条。中英文写在一起，漏翻一条就过不了解码。
private struct BilingualEntry: Decodable {
    let id: String
    let mood: Mood
    let when: Moment?
    let zh: [String]
    let en: [String]

    func line(in language: ContentLanguage) throws -> Line {
        let pair = language == .chinese ? zh : en
        guard pair.count == 2 else {
            throw LineLibrary.LoadError.malformed(id: id)
        }
        return Line(id: id, mood: mood, text: pair[0], aside: pair[1], moment: when)
    }
}

struct LineLibrary: Sendable {
    enum LoadError: Error, Equatable {
        case missing(String)
        case malformed(id: String)
    }

    let lines: [Line]
    private let index: [String: Int]

    init(lines: [Line]) {
        self.lines = lines
        index = Dictionary(uniqueKeysWithValues: lines.enumerated().map { ($0.element.id, $0.offset) })
    }

    init(resource: String = "Lines", bundle: Bundle = .main, language: ContentLanguage = .current) throws {
        guard let url = bundle.url(forResource: resource, withExtension: "json") else {
            throw LoadError.missing(resource)
        }
        let entries = try JSONDecoder().decode([BilingualEntry].self, from: Data(contentsOf: url))
        self.init(lines: try entries.map { try $0.line(in: language) })
    }

    subscript(id: String) -> Line? {
        index[id].map { lines[$0] }
    }

    func lines(for mood: Mood, during moments: Set<Moment>) -> [Line] {
        lines.filter { line in
            guard line.mood == mood else { return false }
            guard let moment = line.moment else { return true }
            return moments.contains(moment)
        }
    }

    /// 随包资源缺失属于打包事故，留一句话兜底，不让界面空着。
    static let bundled: LineLibrary = {
        do {
            return try LineLibrary()
        } catch {
            assertionFailure("Lines.json 读取失败：\(error)")
            return LineLibrary(lines: Mood.allCases.map {
                Line(id: "\($0.rawValue)-fallback", mood: $0, text: String(localized: "widget_sample_text"), aside: "")
            })
        }
    }()

    /// 2.x 的旧卡片。不再抽到，但老用户的收藏和旧小组件的深链还要能打开。
    static let archive: LineLibrary? = try? LineLibrary(resource: "Archive")
}
