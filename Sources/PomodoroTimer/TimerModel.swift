import Foundation
import Combine
import AppKit

enum Phase {
    case focus
    case rest

    var label: String {
        switch self {
        case .focus: return "Focus"
        case .rest:  return "Break"
        }
    }
}

final class TimerModel: ObservableObject {
    @Published var phase: Phase = .focus
    @Published var secondsRemaining: Int = 0
    @Published var isRunning: Bool = false

    /// Title of the current (or most recent) focus session. Persisted so the
    /// next fresh session can default to the last value the user entered.
    @Published var sessionTitle: String = "" {
        didSet {
            UserDefaults.standard.set(sessionTitle, forKey: "lastTitle")
        }
    }

    /// `true` when the next start would begin a brand-new focus session.
    /// Published so the UI can swap between an inline title-picker and a
    /// read-only current-title display.
    @Published private(set) var freshFocusSession: Bool = true

    @Published var focusMinutes: Int {
        didSet {
            UserDefaults.standard.set(focusMinutes, forKey: "focusMinutes")
            if phase == .focus && !isRunning {
                secondsRemaining = focusMinutes * 60
            }
        }
    }

    @Published var breakMinutes: Int {
        didSet {
            UserDefaults.standard.set(breakMinutes, forKey: "breakMinutes")
            if phase == .rest && !isRunning {
                secondsRemaining = breakMinutes * 60
            }
        }
    }

    private var timer: Timer?

    init() {
        let defaults = UserDefaults.standard
        let storedFocus = defaults.object(forKey: "focusMinutes") as? Int ?? 45
        let storedBreak = defaults.object(forKey: "breakMinutes") as? Int ?? 15
        self.focusMinutes = storedFocus
        self.breakMinutes = storedBreak
        self.secondsRemaining = storedFocus * 60
        self.sessionTitle = defaults.string(forKey: "lastTitle") ?? ""
    }

    func toggle() {
        isRunning ? pause() : start()
    }

    /// Starts a brand-new focus session, setting the title first. If the
    /// timer isn't currently in a fresh focus state this behaves exactly
    /// like `start()` and ignores the title.
    func startSession(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if phase == .focus && freshFocusSession {
            if !trimmed.isEmpty {
                sessionTitle = trimmed
            }
            freshFocusSession = false
        }
        start()
    }

    func start() {
        guard !isRunning else { return }
        if phase == .focus {
            freshFocusSession = false
        }
        isRunning = true
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func pause() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }

    func reset() {
        pause()
        secondsRemaining = currentPhaseDuration()
        if phase == .focus {
            freshFocusSession = true
        }
    }

    func skip() {
        pause()
        advancePhase()
    }

    private func tick() {
        if secondsRemaining > 0 {
            secondsRemaining -= 1
            if secondsRemaining == 0 {
                pause()
                NSSound.beep()
                advancePhase()
            }
        }
    }

    private func advancePhase() {
        phase = (phase == .focus) ? .rest : .focus
        secondsRemaining = currentPhaseDuration()
        if phase == .focus {
            freshFocusSession = true
        }
    }

    private func currentPhaseDuration() -> Int {
        phase == .focus ? focusMinutes * 60 : breakMinutes * 60
    }
}
