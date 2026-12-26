import Foundation

/// 一件小到几乎不算事的事。
struct TinyThing: Equatable, Sendable {
    let text: String

    static let all: [TinyThing] = {
        struct Entry: Decodable { let zh: String; let en: String }
        guard let url = Bundle.main.url(forResource: "TinyThings", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return entries.map { TinyThing(text: ContentLanguage.current == .chinese ? $0.zh : $0.en) }
    }()
}
