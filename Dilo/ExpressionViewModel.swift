import Foundation

@MainActor
final class ExpressionViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case loading
        case success(SpanishExpression)
        case error(String)
    }

    @Published var input = ""
    @Published private(set) var state: State = .idle
    @Published private(set) var history: [HistoryItem]

    private let geminiService: GeminiServing
    private let speechService: SpeechService
    private let historyStore: HistoryStore
    private var generationTask: Task<Void, Never>?

    init(
        geminiService: GeminiServing = GeminiService(),
        speechService: SpeechService = SpeechService(),
        historyStore: HistoryStore = HistoryStore()
    ) {
        self.geminiService = geminiService
        self.speechService = speechService
        self.historyStore = historyStore
        history = historyStore.load()
    }

    var canGenerate: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && state != .loading
    }

    func generate() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        generationTask?.cancel()
        speechService.stop()
        state = .loading

        generationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let expression = try await geminiService.generateExpression(from: text)
                try Task.checkCancellation()
                state = .success(expression)
                addToHistory(sourceText: text, expression: expression)
            } catch is CancellationError {
                return
            } catch {
                debugPrint("Generation failed:", error)
                state = .error((error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again.")
            }
        }
    }

    func speak(_ text: String, slowly: Bool) { speechService.speak(text, slowly: slowly) }

    func clear() {
        generationTask?.cancel()
        speechService.stop()
        input = ""
        state = .idle
    }

    func stopSpeaking() { speechService.stop() }

    func openHistoryItem(_ item: HistoryItem) {
        generationTask?.cancel()
        speechService.stop()
        input = item.sourceText
        state = .success(item.expression)
    }

    func clearHistory() {
        history = []
        historyStore.clear()
    }

    private func addToHistory(sourceText: String, expression: SpanishExpression) {
        let item = HistoryItem(id: UUID(), sourceText: sourceText, expression: expression, createdAt: Date())
        history.insert(item, at: 0)
        history = Array(history.prefix(100))
        historyStore.save(history)
    }
}
