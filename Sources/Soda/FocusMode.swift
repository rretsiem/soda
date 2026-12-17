import Observation
import SodaUI
import SwiftUI

@MainActor
@Observable
final class FocusModeState {
    var isOn = false
    var savedColumnVisibility: NavigationSplitViewVisibility = .detailOnly
    var savedShowOutline = false

    func enter(in model: WindowModel) {
        guard !isOn else { return }
        savedColumnVisibility = model.columnVisibility
        savedShowOutline = model.showOutline
        isOn = true
        model.columnVisibility = .detailOnly
        model.showOutline = false
        model.find.dismiss()
    }

    func exit(in model: WindowModel) {
        guard isOn else { return }
        isOn = false
        model.columnVisibility = savedColumnVisibility
        model.showOutline = savedShowOutline
    }

    func toggle(in model: WindowModel) {
        if isOn {
            exit(in: model)
        } else {
            enter(in: model)
        }
    }
}

extension WindowModel {
    func toggleFocusMode() {
        withAnimation(Animation.easeInOut(duration: 0.18).unlessReduced(reduceMotion)) {
            focus.toggle(in: self)
        }
    }

    func exitFocusMode() {
        withAnimation(Animation.easeInOut(duration: 0.18).unlessReduced(reduceMotion)) {
            focus.exit(in: self)
        }
    }
}
