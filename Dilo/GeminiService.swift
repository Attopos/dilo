import Foundation

protocol GeminiServing: Sendable {
    func generateExpression(from sourceText: String) async throws -> SpanishExpression
}

enum GeminiServiceError: Error, LocalizedError {
    case missingAPIKey
    case network
    case invalidResponse
    case rateLimited
    case serviceUnavailable

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: "Gemini API Key is not configured. See the README for setup instructions."
        case .network: "Could not connect. Check your internet connection and try again."
        case .invalidResponse: "Gemini returned an invalid response. Please try again."
        case .rateLimited: "Too many requests. Please try again later."
        case .serviceUnavailable: "The API is temporarily unavailable. Please try again later."
        }
    }
}

struct GeminiService: GeminiServing {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        session = URLSession(configuration: configuration)
    }

    func generateExpression(from sourceText: String) async throws -> SpanishExpression {
        guard let apiKey = Configuration.geminiAPIKey else {
            throw GeminiServiceError.missingAPIKey
        }
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-lite:generateContent") else {
            throw GeminiServiceError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONEncoder().encode(makeRequest(sourceText: sourceText))

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            debugPrint("Gemini network error:", error)
            throw GeminiServiceError.network
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GeminiServiceError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            debugPrint("Gemini HTTP status:", httpResponse.statusCode)
            switch httpResponse.statusCode {
            case 429: throw GeminiServiceError.rateLimited
            case 500...599: throw GeminiServiceError.serviceUnavailable
            default: throw GeminiServiceError.invalidResponse
            }
        }

        do {
            let envelope = try JSONDecoder().decode(GeminiResponse.self, from: data)
            guard let text = envelope.candidates.first?.content.parts.first?.text else {
                throw GeminiServiceError.invalidResponse
            }
            return try parseExpression(from: text)
        } catch let error as GeminiServiceError {
            throw error
        } catch {
            debugPrint("Gemini decode error:", error)
            throw GeminiServiceError.invalidResponse
        }
    }

    private func parseExpression(from raw: String) throws -> SpanishExpression {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned.replacingOccurrences(of: #"^```(?:json)?\s*"#, with: "", options: .regularExpression)
            cleaned = cleaned.replacingOccurrences(of: #"\s*```$"#, with: "", options: .regularExpression)
        }
        guard let data = cleaned.data(using: .utf8),
              let expression = try? JSONDecoder().decode(SpanishExpression.self, from: data),
              !expression.primary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !expression.casual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !expression.breakdown.isEmpty,
              !expression.casualBreakdown.isEmpty,
              expression.breakdown.allSatisfy({
                  !$0.word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && !$0.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }),
              expression.casualBreakdown.allSatisfy({
                  !$0.word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && !$0.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }) else {
            throw GeminiServiceError.invalidResponse
        }
        return expression
    }

    private func makeRequest(sourceText: String) -> GeminiRequest {
        let systemPrompt = """
        Detect the language of the user's input automatically and convert their intended meaning into Spanish.
        The input may be in any language. Preserve the intended meaning rather than the source sentence structure.
        Produce natural everyday Spanish that a native speaker would realistically use.
        Prefer neutral Spanish that is widely understood. Keep the expression concise.
        Avoid textbook-like or overly formal phrasing unless the context requires it.
        Return valid JSON only. Do not include Markdown code fences.
        Do not add explanations outside the JSON structure.
        The JSON must contain exactly: primary, casual, note, breakdown, and casualBreakdown.
        primary, casual, and note must be strings. breakdown and casualBreakdown must be arrays of objects with exactly two string fields: word and meaning.
        primary is the most natural and safe expression; casual is a more conversational alternative.
        note is one very short note written in the user's detected source language, only when a regional or tone difference is worth mentioning; otherwise use an empty string.
        Break down every word in the primary expression in its original order. Create exactly one breakdown item for each whitespace-separated Spanish word; never combine multiple words into one item. Each meaning must be concise and written in the user's detected source language. Keep punctuation attached to its word and do not create punctuation-only entries.
        Apply the same rules to casualBreakdown, using every word from the casual expression in its original order.
        """
        return GeminiRequest(
            systemInstruction: .init(parts: [.init(text: systemPrompt)]),
            contents: [.init(parts: [.init(text: sourceText)])],
            generationConfig: .init(
                responseMimeType: "application/json",
                responseSchema: .init(
                    type: "OBJECT",
                    properties: [
                        "primary": .init(type: "STRING"),
                        "casual": .init(type: "STRING"),
                        "note": .init(type: "STRING"),
                        "breakdown": .init(
                            type: "ARRAY",
                            items: .init(
                                type: "OBJECT",
                                properties: [
                                    "word": .init(type: "STRING"),
                                    "meaning": .init(type: "STRING")
                                ],
                                required: ["word", "meaning"]
                            )
                        ),
                        "casualBreakdown": .init(
                            type: "ARRAY",
                            items: .init(
                                type: "OBJECT",
                                properties: [
                                    "word": .init(type: "STRING"),
                                    "meaning": .init(type: "STRING")
                                ],
                                required: ["word", "meaning"]
                            )
                        )
                    ],
                    required: ["primary", "casual", "note", "breakdown", "casualBreakdown"]
                )
            )
        )
    }
}

private struct GeminiRequest: Encodable {
    let systemInstruction: Content
    let contents: [Content]
    let generationConfig: GenerationConfig

    enum CodingKeys: String, CodingKey {
        case systemInstruction = "system_instruction"
        case contents
        case generationConfig
    }

    struct Content: Encodable { let parts: [Part] }
    struct Part: Encodable { let text: String }
    struct GenerationConfig: Encodable {
        let responseMimeType: String
        let responseSchema: Schema
    }
    final class Schema: Encodable {
        let type: String
        var properties: [String: Schema]?
        var required: [String]?
        var items: Schema?

        init(type: String, properties: [String: Schema]? = nil, required: [String]? = nil, items: Schema? = nil) {
            self.type = type
            self.properties = properties
            self.required = required
            self.items = items
        }
    }
}

private struct GeminiResponse: Decodable {
    let candidates: [Candidate]
    struct Candidate: Decodable { let content: Content }
    struct Content: Decodable { let parts: [Part] }
    struct Part: Decodable { let text: String? }
}
