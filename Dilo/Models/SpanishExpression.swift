import Foundation

struct SpanishExpression: Codable, Equatable, Sendable {
    let primary: String
    let casual: String
    let note: String
    let breakdown: [WordMeaning]
    let casualBreakdown: [WordMeaning]

    enum CodingKeys: String, CodingKey {
        case primary, casual, note, breakdown, casualBreakdown
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        primary = try container.decode(String.self, forKey: .primary)
        casual = try container.decode(String.self, forKey: .casual)
        note = try container.decode(String.self, forKey: .note)
        breakdown = try container.decode([WordMeaning].self, forKey: .breakdown)
        casualBreakdown = try container.decodeIfPresent([WordMeaning].self, forKey: .casualBreakdown) ?? []
    }
}

struct WordMeaning: Codable, Equatable, Sendable, Identifiable {
    let word: String
    let meaning: String

    var id: String { "\(word)-\(meaning)" }
}

struct HistoryItem: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    let sourceText: String
    let expression: SpanishExpression
    let createdAt: Date
}
