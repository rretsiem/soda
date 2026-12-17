import Observation
import SodaCore
import SodaUI
import SwiftUI

@MainActor
@Observable
final class FindState {
    var isPresented = false
    var query = ""
    var focusTrigger = 0
    var matches: [FindMatch] = []
    var activeIndex = 0

    var activeMatch: FindMatch? {
        guard matches.indices.contains(activeIndex) else { return nil }
        return matches[activeIndex]
    }

    func toggle() {
        isPresented.toggle()
        if isPresented {
            focusTrigger += 1
        } else {
            clear()
        }
    }

    func dismiss() {
        isPresented = false
        clear()
    }

    func update(blocks: [MarkdownBlock]) {
        guard !query.isEmpty else {
            matches = []
            activeIndex = 0
            return
        }
        matches = FindMatcher.matches(in: blocks, query: query)
        activeIndex = matches.isEmpty ? 0 : min(activeIndex, matches.count - 1)
    }

    func next() {
        guard !matches.isEmpty else { return }
        activeIndex = (activeIndex + 1) % matches.count
    }

    func previous() {
        guard !matches.isEmpty else { return }
        activeIndex = (activeIndex - 1 + matches.count) % matches.count
    }

    private func clear() {
        query = ""
        matches = []
        activeIndex = 0
    }
}

struct FindBar: View {
    @Bindable var find: FindState
    let palette: ThemePalette

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var draftQuery = ""
    @FocusState private var isFocused: Bool

    private var countLabel: String {
        find.matches.isEmpty ? "0 / 0" : "\(find.activeIndex + 1) / \(find.matches.count)"
    }

    var body: some View {
        let bar = HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.secondaryText.color)
            TextField("Find in document…", text: $draftQuery)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onSubmit {
                    if draftQuery != find.query {
                        find.query = draftQuery
                    } else {
                        find.next()
                    }
                }
                .onKeyPress(keys: [.return], phases: .down) { press in
                    guard press.modifiers.contains(.shift) else { return .ignored }
                    if draftQuery != find.query {
                        find.query = draftQuery
                    } else {
                        find.previous()
                    }
                    return .handled
                }
                .onExitCommand {
                    find.dismiss()
                }
            if !find.query.isEmpty {
                Text(countLabel)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryText.color)
                    .padding(.trailing, 2)
            }
            if !draftQuery.isEmpty {
                Button {
                    draftQuery = ""
                    find.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.secondaryText.color)
                        .frame(minWidth: 24, minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
            Button {
                find.previous()
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .medium))
                    .frame(minWidth: 24, minHeight: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(palette.secondaryText.color)
            .disabled(find.matches.isEmpty)
            .help("Previous match (⇧⌘G)")
            .accessibilityLabel("Previous match")

            Button {
                find.next()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .medium))
                    .frame(minWidth: 24, minHeight: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(palette.secondaryText.color)
            .disabled(find.matches.isEmpty)
            .help("Next match (⌘G)")
            .accessibilityLabel("Next match")

            Button {
                find.dismiss()
            } label: {
                Text("Done")
                    .font(.system(size: 12, weight: .medium))
                    .frame(minWidth: 24, minHeight: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(palette.secondaryText.color)
            .padding(.leading, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: 420)

        Group {
            if reduceTransparency {
                bar
                    .background(palette.codeBackground.color, in: .capsule)
                    .overlay {
                        Capsule()
                            .strokeBorder(palette.border.color, lineWidth: 1)
                    }
            } else {
                bar
                    .glassEffect(.regular, in: .capsule)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 4)
        .onAppear {
            draftQuery = find.query
            isFocused = true
        }
        .onChange(of: find.focusTrigger) { _, _ in
            isFocused = true
        }
        .onChange(of: find.query) { _, newValue in
            if newValue != draftQuery {
                draftQuery = newValue
            }
        }
        .task(id: draftQuery) {
            if draftQuery.isEmpty {
                find.query = ""
                return
            }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            find.query = draftQuery
        }
    }
}

struct FindCommands: Commands {
    @FocusedValue(\.windowModel) private var model

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Button("Find…") {
                model?.toggleFind()
            }
            .keyboardShortcut("f", modifiers: .command)

            Button("Find Next") {
                model?.find.next()
            }
            .keyboardShortcut("g", modifiers: .command)
            .disabled(model?.find.matches.isEmpty ?? true)

            Button("Find Previous") {
                model?.find.previous()
            }
            .keyboardShortcut("g", modifiers: [.command, .shift])
            .disabled(model?.find.matches.isEmpty ?? true)
        }
    }
}
