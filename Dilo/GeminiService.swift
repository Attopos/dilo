import Foundation

protocol GeminiServing: Sendable {
    func generateExpression(from sourceText: String) async throws -> SpanishExpression
}

enum GeminiServiceError: Error, LocalizedError {
    case missingAPIKey
    case network
    case invalidResponse
    case invalidAPIKey
    case rateLimited
    case serviceUnavailable

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: "Gemini API Key is not configured. See the README for setup instructions."
        case .network: "Could not connect. Check your internet connection and try again."
        case .invalidResponse: "Gemini returned an invalid response. Please try again."
        case .invalidAPIKey: "The Gemini API Key was rejected. Check your API configuration."
        case .rateLimited: "Too many requests. Please try again later."
        case .serviceUnavailable: "The API is temporarily unavailable. Please try again later."
        }
    }
}

struct GeminiService: GeminiServing {
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 45
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = true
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
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONEncoder().encode(makeRequest(sourceText: sourceText))

        let data: Data
        let response: URLResponse
        (data, response) = try await perform(request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GeminiServiceError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            debugPrint("Gemini HTTP status:", httpResponse.statusCode)
            switch httpResponse.statusCode {
            case 401, 403: throw GeminiServiceError.invalidAPIKey
            case 429: throw GeminiServiceError.rateLimited
            case 500...599: throw GeminiServiceError.serviceUnavailable
            default: throw GeminiServiceError.invalidResponse
            }
        }

        do {
            let envelope = try JSONDecoder().decode(GeminiResponse.self, from: data)
            let textParts = envelope.candidates
                .flatMap(\.content.parts)
                .compactMap(\.text)

            guard let expression = textParts.reversed().lazy.compactMap({ text in
                try? parseExpression(from: text)
            }).first else {
                #if DEBUG
                debugPrint("Gemini response contained no valid expression. Text parts:", textParts.count)
                #endif
                throw GeminiServiceError.invalidResponse
            }
            return expression
        } catch let error as GeminiServiceError {
            throw error
        } catch {
            debugPrint("Gemini decode error:", error)
            throw GeminiServiceError.invalidResponse
        }
    }

    private func perform(_ request: URLRequest) async throws -> (Data, URLResponse) {
        for attempt in 0..<2 {
            do {
                return try await session.data(for: request)
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where attempt == 0 && isRetryable(error) {
                debugPrint("Transient Gemini network error; retrying:", error.code.rawValue)
                try await Task.sleep(for: .milliseconds(400))
            } catch {
                debugPrint("Gemini network error:", error)
                throw GeminiServiceError.network
            }
        }
        throw GeminiServiceError.network
    }

    private func isRetryable(_ error: URLError) -> Bool {
        switch error.code {
        case .timedOut, .networkConnectionLost, .cannotConnectToHost,
             .cannotFindHost, .dnsLookupFailed, .notConnectedToInternet,
             .secureConnectionFailed:
            true
        default:
            false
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
        Detect the input language and express its intent in concise, natural, neutral everyday Spanish—not a literal translation.
        primary: safest natural phrasing. casual: a more conversational alternative.
        note: a very short note in the source language only when tone or region matters; otherwise "".
        breakdown and casualBreakdown: exactly one item per whitespace-separated word of their respective Spanish sentence, in order. Never combine words. Keep punctuation attached. meaning must be concise and in the source language.
        Return valid JSON only, with no Markdown or extra text.
        """
        return GeminiRequest(
            systemInstruction: .init(parts: [.init(text: systemPrompt)]),
            contents: [.init(parts: [.init(text: sourceText)])],
            generationConfig: .init(
                responseMimeType: "application/json",
                maxOutputTokens: 768,
                thinkingConfig: .init(thinkingLevel: "minimal"),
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
        let maxOutputTokens: Int
        let thinkingConfig: ThinkingConfig
        let responseSchema: Schema
    }
    struct ThinkingConfig: Encodable { let thinkingLevel: String }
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
