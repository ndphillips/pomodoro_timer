import Foundation

/// Deterministic mapping from a session title to an SF Symbol name.
/// Presets get an explicitly-chosen icon; everything else falls back to a
/// stable hash of the title so the same title always yields the same icon
/// across runs.
enum IconLibrary {
    struct Preset: Equatable {
        let title: String
        let icon: String
    }

    /// Recommended task titles shown as quick-pick buttons in the prompt.
    /// Each has a hand-chosen, topic-relevant SF Symbol.
    static let presets: [Preset] = [
        Preset(title: "Email & Texting Tidying", icon: "envelope.fill"),
        Preset(title: "Daily Planning",          icon: "calendar"),
        Preset(title: "Notion Tidying",          icon: "doc.text.fill")
    ]

    /// Lowercased preset titles, cached so callers (recents filter, dedup
    /// check) don't rebuild the set on every lookup.
    static let presetTitlesLowercased: Set<String> =
        Set(presets.map { $0.title.lowercased() })

    static func isPreset(_ title: String) -> Bool {
        let lower = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return presetTitlesLowercased.contains(lower)
    }

    /// Curated, mostly geometric/primary-shape symbols to match the Bauhaus feel.
    static let symbols: [String] = [
        "circle.fill",
        "square.fill",
        "triangle.fill",
        "diamond.fill",
        "hexagon.fill",
        "star.fill",
        "moon.fill",
        "sun.max.fill",
        "sparkles",
        "flame.fill",
        "bolt.fill",
        "leaf.fill",
        "drop.fill",
        "book.fill",
        "pencil.tip",
        "paintbrush.fill",
        "hammer.fill",
        "gear",
        "globe",
        "cube.fill",
        "waveform",
        "atom",
        "infinity",
        "music.note",
        "camera.fill",
        "paperplane.fill",
        "heart.fill",
        "flag.fill",
        "bell.fill",
        "brain.head.profile",
        "terminal.fill",
        "chart.bar.fill"
    ]

    static let defaultSymbol = "timer"

    static func icon(for title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return defaultSymbol }

        // Presets always win over the random mapping.
        let lower = trimmed.lowercased()
        if let preset = presets.first(where: { $0.title.lowercased() == lower }) {
            return preset.icon
        }

        let hash = stableHash(lower)
        return symbols[hash % symbols.count]
    }

    /// djb2 — stable across processes, unlike Swift's `String.hashValue` which
    /// is randomized per-launch.
    private static func stableHash(_ s: String) -> Int {
        var h: UInt64 = 5381
        for byte in s.utf8 {
            h = (h &* 33) &+ UInt64(byte)
        }
        return Int(h & UInt64(Int.max))
    }
}
