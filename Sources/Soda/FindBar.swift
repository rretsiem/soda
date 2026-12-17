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

    func toggle() {
        isPresented.toggle()
        if isPresented {
            focusTrigger += 1
        } else {
            query = ""
        }
    }

    func dismiss() {
        isPresented = false
        query = ""
    }
}

struct FindBar: View {
    @Bindable var find: FindState
    let palette: ThemePalette

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.secondaryText.color)
            TextField("Find in document…", text: $find.query)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onExitCommand {
                    find.dismiss()
                }
            if !find.query.isEmpty {
                Button {
                    find.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.secondaryText.color)
                }
                .buttonStyle(.plain)
            }
            Button("Done") {
                find.dismiss()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(palette.secondaryText.color)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: 420)
        .glassEffect(.regular, in: .capsule)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .onAppear {
            isFocused = true
        }
        .onChange(of: find.focusTrigger) { _, _ in
            isFocused = true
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
        }
    }
}
