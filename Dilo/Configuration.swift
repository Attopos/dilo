import Foundation

enum Configuration {
    static var geminiAPIKey: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "GeminiAPIKey") as? String else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed != "YOUR_GEMINI_API_KEY",
              !trimmed.contains("$(") else { return nil }
        return trimmed
    }
}

