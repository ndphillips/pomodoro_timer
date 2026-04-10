import Cocoa
import SwiftUI
import Combine

final class AppActions: ObservableObject {
    var enterFullScreen: () -> Void = {}
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var window: NSWindow!
    private let timerModel = TimerModel()
    private let appActions = AppActions()
    private lazy var fullScreen = FullScreenWindowController(timerModel: timerModel)

    private var cancellables = Set<AnyCancellable>()

    // Menu bar scrolling state
    private var scrollTimer: Timer?
    private var scrollOffset: Int = 0
    private var lastRenderedTitle: String = ""
    private var lastIconName: String = ""
    private let titleFieldWidth = 16      // fixed char count reserved for the title
    private let scrollGap = "   "         // separator when title loops

    // Fixed rendering font for the menu bar button.
    private let menuBarFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)

    func applicationDidFinishLaunching(_ notification: Notification) {
        appActions.enterFullScreen = { [weak self] in self?.fullScreen.toggle() }

        setupMenuBar()
        setupWindow()
        startScrollTimer()

        // Re-render the menu bar whenever any relevant state changes.
        Publishers.CombineLatest4(
            timerModel.$phase,
            timerModel.$secondsRemaining,
            timerModel.$sessionTitle,
            timerModel.$isRunning
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _, _ in
            self?.renderMenuBar()
        }
        .store(in: &cancellables)
    }

    // MARK: - Menu bar setup

    private func setupMenuBar() {
        // Fixed length so the whole item never resizes as the title marquee
        // shifts — this is what keeps "Focus XX:XX" anchored.
        statusItem = NSStatusBar.system.statusItem(withLength: 300)

        if let button = statusItem.button {
            button.font = menuBarFont
            button.imagePosition = .imageLeading
            button.alignment = .left          // anchor content to the left edge
            button.lineBreakMode = .byClipping
        }

        let menu = NSMenu()

        let toggleItem = NSMenuItem(title: "Start / Pause", action: #selector(toggleTimer), keyEquivalent: "s")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let resetItem = NSMenuItem(title: "Reset", action: #selector(resetTimer), keyEquivalent: "r")
        resetItem.target = self
        menu.addItem(resetItem)

        let skipItem = NSMenuItem(title: "Skip Phase", action: #selector(skipPhase), keyEquivalent: "n")
        skipItem.target = self
        menu.addItem(skipItem)

        menu.addItem(.separator())

        let showItem = NSMenuItem(title: "Show Window", action: #selector(showWindow), keyEquivalent: "w")
        showItem.target = self
        menu.addItem(showItem)

        let fullScreenItem = NSMenuItem(title: "Enter Full Screen", action: #selector(toggleFullScreen), keyEquivalent: "f")
        fullScreenItem.keyEquivalentModifierMask = [.command, .shift]
        fullScreenItem.target = self
        menu.addItem(fullScreenItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Window

    private func setupWindow() {
        let rootView = ContentView()
            .environmentObject(timerModel)
            .environmentObject(appActions)
        let hosting = NSHostingController(rootView: rootView)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 760),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Pomodoro"
        window.contentViewController = hosting
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Menu bar rendering (scroll + icon)

    private func startScrollTimer() {
        let t = Timer(timeInterval: 0.28, repeats: true) { [weak self] _ in
            self?.advanceScroll()
        }
        RunLoop.main.add(t, forMode: .common)
        scrollTimer = t
        renderMenuBar()
    }

    private func advanceScroll() {
        scrollOffset += 1
        renderMenuBar()
    }

    private func renderMenuBar() {
        guard let button = statusItem?.button else { return }

        let title = timerModel.sessionTitle
        if title != lastRenderedTitle {
            scrollOffset = 0
            lastRenderedTitle = title
        }

        // Timer text, e.g. "Focus 45:00" — always the same character count
        // so it occupies the same width in a monospaced font. Minutes are
        // zero-padded so "9:59" doesn't shrink the field.
        let phaseLabel = timerModel.phase.label
        let mins = timerModel.secondsRemaining / 60
        let secs = timerModel.secondsRemaining % 60
        let timerText = String(format: "%@ %02d:%02d", phaseLabel, mins, secs)

        // Fixed-width title field (16 chars or empty).
        let titleField = renderedTitleField(title: title)

        let fullText = titleField.isEmpty
            ? " " + timerText
            : " " + timerText + "   " + titleField

        // Use attributedTitle so the monospaced font is guaranteed — setting
        // `button.title` on an NSStatusBarButton doesn't always retain the
        // font we set on the button.
        let attrs: [NSAttributedString.Key: Any] = [
            .font: menuBarFont,
            .foregroundColor: NSColor.labelColor
        ]
        button.attributedTitle = NSAttributedString(string: fullText, attributes: attrs)

        // Only swap the icon when the name actually changes, so the button
        // doesn't relayout on every scroll tick.
        let iconName = title.isEmpty ? IconLibrary.defaultSymbol : IconLibrary.icon(for: title)
        if iconName != lastIconName {
            if let image = NSImage(systemSymbolName: iconName, accessibilityDescription: title) {
                image.isTemplate = true
                button.image = image
            }
            lastIconName = iconName
        }
    }

    /// Produces a `titleFieldWidth`-character string: padded if the title is
    /// short, scrolled as a marquee if it's longer than the field.
    private func renderedTitleField(title: String) -> String {
        if title.isEmpty { return "" }

        let chars = Array(title)
        if chars.count <= titleFieldWidth {
            // Reset any leftover offset so short titles render stably
            return String(chars) + String(repeating: " ", count: titleFieldWidth - chars.count)
        }

        // Marquee: loop = title + gap, grab W chars starting at (offset % loopLen)
        let loop = Array(title + scrollGap)
        let loopLen = loop.count
        let start = ((scrollOffset % loopLen) + loopLen) % loopLen
        var out = ""
        out.reserveCapacity(titleFieldWidth)
        for i in 0..<titleFieldWidth {
            out.append(loop[(start + i) % loopLen])
        }
        return out
    }

    // MARK: - Actions

    /// When we're in a fresh focus state the only place the user can pick a
    /// title is the main window's inline picker, so bring it forward instead
    /// of silently starting with whatever title was previously set.
    @objc private func toggleTimer() {
        if timerModel.phase == .focus && timerModel.freshFocusSession && !timerModel.isRunning {
            showWindow()
        } else {
            timerModel.toggle()
        }
    }

    @objc private func resetTimer() { timerModel.reset() }
    @objc private func skipPhase()  { timerModel.skip() }

    @objc private func showWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func toggleFullScreen() {
        fullScreen.toggle()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { window.makeKeyAndOrderFront(nil) }
        NSApp.activate(ignoringOtherApps: true)
        return true
    }
}
