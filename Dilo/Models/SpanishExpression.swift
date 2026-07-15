import Foundation

struct SpanishExpression: Codable, Equatable, Sendable {
    let primary: String
    let casual: String
    let note: String
    let breakdown: [WordMeaning]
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
