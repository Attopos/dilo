import Foundation

struct HistoryStore {
    private let defaults: UserDefaults
    private let key = "expressionHistory"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> [HistoryItem] {
        guard let data = defaults.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([HistoryItem].self, from: data)
        } catch {
            debugPrint("History decode error:", error)
            return []
        }
    }

    func save(_ items: [HistoryItem]) {
        do {
            defaults.set(try JSONEncoder().encode(items), forKey: key)
        } catch {
            debugPrint("History save error:", error)
        }
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
