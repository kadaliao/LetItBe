import AppIntents

extension Mood: AppEnum {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent_mood_type")
    static let caseDisplayRepresentations: [Mood: DisplayRepresentation] = [
        .tired: DisplayRepresentation(title: "mood_tired", subtitle: "mood_tired_summary"),
        .numb: DisplayRepresentation(title: "mood_numb", subtitle: "mood_numb_summary"),
        .hide: DisplayRepresentation(title: "mood_hide", subtitle: "mood_hide_summary"),
        .annoyed: DisplayRepresentation(title: "mood_annoyed", subtitle: "mood_annoyed_summary")
    ]
}
