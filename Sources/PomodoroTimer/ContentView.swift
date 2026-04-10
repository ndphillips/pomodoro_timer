import SwiftUI

// Bauhaus palette: primary colors on white, heavy black rules.
private enum Bauhaus {
    static let red    = Color(red: 0.87, green: 0.18, blue: 0.16)
    static let yellow = Color(red: 0.98, green: 0.80, blue: 0.08)
    static let blue   = Color(red: 0.10, green: 0.30, blue: 0.75)
    static let ink    = Color.black
    static let paper  = Color.white
}

struct ContentView: View {
    @EnvironmentObject var model: TimerModel
    @EnvironmentObject var actions: AppActions
    @ObservedObject private var recents = RecentsStore.shared

    @State private var titleInput: String = ""

    private var accent: Color {
        model.phase == .focus ? Bauhaus.red : Bauhaus.blue
    }

    /// Show the inline title picker only when a brand-new focus session is
    /// about to begin. During a running/paused/break phase we just show the
    /// locked-in title.
    private var showingPicker: Bool {
        model.phase == .focus && model.freshFocusSession && !model.isRunning
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(accent)
                .frame(height: 10)

            VStack(spacing: 0) {
                Spacer().frame(height: 20)

                HStack(spacing: 12) {
                    Rectangle()
                        .fill(accent)
                        .frame(width: 14, height: 14)
                    Text(model.phase.label.uppercased())
                        .font(.system(size: 13, weight: .heavy))
                        .tracking(6)
                        .foregroundColor(Bauhaus.ink)
                }

                Spacer().frame(height: 14)

                if showingPicker {
                    TitlePicker(titleInput: $titleInput)
                        .padding(.horizontal, 24)
                } else {
                    currentTitleDisplay
                        .padding(.horizontal, 24)
                }

                Spacer().frame(height: 16)

                Text(timeString)
                    .font(.system(size: 72, weight: .light, design: .monospaced))
                    .foregroundColor(Bauhaus.ink)
                    .monospacedDigit()

                Spacer().frame(height: 16)

                HStack(spacing: 20) {
                    Circle()
                        .fill(model.isRunning ? accent : Bauhaus.paper)
                        .overlay(Circle().stroke(Bauhaus.ink, lineWidth: 2))
                        .frame(width: 16, height: 16)
                    Rectangle()
                        .fill(model.isRunning ? Bauhaus.yellow : Bauhaus.paper)
                        .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
                        .frame(width: 16, height: 16)
                }

                Spacer().frame(height: 22)

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        BauhausButton(
                            label: model.isRunning ? "PAUSE" : "START",
                            fill: Bauhaus.yellow,
                            action: handleStartPause
                        )
                        BauhausButton(label: "RESET", fill: Bauhaus.paper) { model.reset() }
                        BauhausButton(label: "SKIP",  fill: Bauhaus.paper) { model.skip() }
                    }
                    BauhausButton(label: "FULL  SCREEN", fill: Bauhaus.blue.opacity(0.15)) {
                        actions.enterFullScreen()
                    }
                }
                .padding(.horizontal, 24)

                Spacer().frame(height: 22)

                Rectangle()
                    .fill(Bauhaus.ink)
                    .frame(height: 2)
                    .padding(.horizontal, 24)

                Spacer().frame(height: 16)

                VStack(spacing: 12) {
                    SettingRow(label: "FOCUS", value: $model.focusMinutes, swatch: Bauhaus.red)
                    SettingRow(label: "BREAK", value: $model.breakMinutes, swatch: Bauhaus.blue)
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 20)
            }
        }
        .frame(width: 380, height: 700)
        .background(Bauhaus.paper)
        .onAppear {
            if titleInput.isEmpty {
                titleInput = model.sessionTitle
            }
        }
        .onChange(of: model.freshFocusSession) { isFresh in
            // Re-prime the picker after a reset or phase advance so the user
            // sees their last title as the default instead of stale input.
            if isFresh {
                titleInput = model.sessionTitle
            }
        }
    }

    private var currentTitleDisplay: some View {
        let isEmpty = model.sessionTitle.isEmpty
        let opacity = isEmpty ? 0.35 : 0.9
        return HStack(spacing: 10) {
            Image(systemName: IconLibrary.icon(for: model.sessionTitle))
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(Bauhaus.ink.opacity(opacity))
            Text(isEmpty ? "—" : model.sessionTitle)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(Bauhaus.ink.opacity(opacity))
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private var timeString: String {
        let m = model.secondsRemaining / 60
        let s = model.secondsRemaining % 60
        return String(format: "%02d:%02d", m, s)
    }

    private func handleStartPause() {
        if model.isRunning {
            model.pause()
        } else if showingPicker {
            // `add` handles trim + empty + core filter, so no pre-guarding here.
            RecentsStore.shared.add(titleInput)
            model.startSession(title: titleInput)
        } else {
            model.start()
        }
    }
}

// MARK: - Title picker

private struct TitlePicker: View {
    @Binding var titleInput: String
    @ObservedObject private var recents = RecentsStore.shared

    var body: some View {
        let recentTitles = recents.displayList()

        return VStack(alignment: .leading, spacing: 8) {
            sectionHeader("CORE")
            VStack(spacing: 4) {
                ForEach(IconLibrary.presets, id: \.title) { preset in
                    row(title: preset.title, icon: preset.icon, onDelete: nil)
                }
            }

            if !recentTitles.isEmpty {
                sectionHeader("RECENT").padding(.top, 4)
                VStack(spacing: 4) {
                    ForEach(recentTitles, id: \.self) { title in
                        row(title: title, icon: IconLibrary.icon(for: title)) {
                            recents.remove(title)
                            if matches(title) { titleInput = "" }
                        }
                    }
                }
            }

            TextField("Custom session title", text: $titleInput)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundColor(Bauhaus.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                .padding(.top, 6)
        }
    }

    private func row(title: String, icon: String, onDelete: (() -> Void)?) -> PickerRow {
        PickerRow(
            title: title,
            icon: icon,
            isSelected: matches(title),
            onSelect: { titleInput = title },
            onDelete: onDelete
        )
    }

    private func matches(_ title: String) -> Bool {
        titleInput.caseInsensitiveCompare(title) == .orderedSame
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy))
            .tracking(3)
            .foregroundColor(Bauhaus.ink.opacity(0.55))
    }
}

private struct PickerRow: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onSelect) {
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .regular))
                        .frame(width: 16)
                    Text(title)
                        .font(.system(size: 12, weight: isSelected ? .heavy : .regular))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .foregroundColor(Bauhaus.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? Bauhaus.yellow : Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
            }
            .buttonStyle(.plain)

            if let onDelete {
                Button(action: onDelete) {
                    Text("×")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Bauhaus.ink)
                        .frame(width: 26, height: 26)
                        .background(Bauhaus.paper)
                        .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Small components

private struct BauhausButton: View {
    let label: String
    let fill: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: .black))
                .tracking(2)
                .foregroundColor(Bauhaus.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(fill)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

private struct SettingRow: View {
    let label: String
    @Binding var value: Int
    let swatch: Color

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(swatch)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
                .frame(width: 14, height: 14)

            Text(label)
                .font(.system(size: 11, weight: .heavy))
                .tracking(3)
                .foregroundColor(Bauhaus.ink)

            Spacer()

            StepperSquare(symbol: "−") {
                if value > 1 { value -= 1 }
            }

            Text("\(value)")
                .font(.system(size: 16, weight: .medium, design: .monospaced))
                .foregroundColor(Bauhaus.ink)
                .frame(width: 38)
                .monospacedDigit()

            StepperSquare(symbol: "+") {
                if value < 180 { value += 1 }
            }

            Text("MIN")
                .font(.system(size: 10, weight: .heavy))
                .tracking(2)
                .foregroundColor(Bauhaus.ink.opacity(0.55))
        }
    }
}

private struct StepperSquare: View {
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Bauhaus.ink)
                .frame(width: 26, height: 26)
                .background(Bauhaus.paper)
                .overlay(Rectangle().stroke(Bauhaus.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}
