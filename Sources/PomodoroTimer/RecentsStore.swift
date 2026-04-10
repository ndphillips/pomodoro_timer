import Foundation
import Combine

/// Persists the 3 most-recently-used custom session titles. Core preset
/// titles never enter the store, so the Recent section can never duplicate
/// what's shown under Core.
final class RecentsStore: ObservableObject {
    static let shared = RecentsStore()

    @Published private(set) var titles: [String]

    private let key = "recentTitles"
    let maxCount = 3

    private init() {
        self.titles = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    /// Current recents with any core-preset titles filtered out, so callers
    /// don't have to repeat the filter at every use site.
    func displayList() -> [String] {
        titles.filter { !IconLibrary.presetTitlesLowercased.contains($0.lowercased()) }
    }

    /// Inserts `title` at the front of the list (MRU), deduplicating
    /// case-insensitively and trimming to `maxCount` entries. Empty and
    /// core-preset titles are silently ignored.
    func add(_ title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if IconLibrary.presetTitlesLowercased.contains(trimmed.lowercased()) { return }

        var all = titles
        all.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        all.insert(trimmed, at: 0)
        if all.count > maxCount { all = Array(all.prefix(maxCount)) }
        titles = all
        UserDefaults.standard.set(all, forKey: key)
    }

    func remove(_ title: String) {
        var all = titles
        all.removeAll { $0.caseInsensitiveCompare(title) == .orderedSame }
        titles = all
        UserDefaults.standard.set(all, forKey: key)
    }
}
