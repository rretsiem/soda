import AppKit
import Observation
import SodaCore
import SodaUI
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class WindowModel {
    let session = DocumentSession()
    let find = FindState()
    let focus = FocusModeState()
    let autoFollow = AutoFollowState()
    let review = ReviewState()

    var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    var showOutline = false
    var showAppearancePopover = false
    var isDropTargeted = false
    var reduceMotion = false
    var scrollTarget: String?
    var pendingAnchor: String?

    func open(_ url: URL) {
        pendingAnchor = nil
        let openedFolder = session.open(url)
        if openedFolder {
            columnVisibility = .all
        }
    }

    func toggleSidebar() {
        withAnimation(Animation.easeInOut(duration: 0.18).unlessReduced(reduceMotion)) {
            columnVisibility = (columnVisibility == .detailOnly) ? .all : .detailOnly
        }
    }

    func toggleOutline() {
        withAnimation(Animation.easeInOut(duration: 0.18).unlessReduced(reduceMotion)) {
            showOutline.toggle()
        }
    }

    func toggleFind() {
        withAnimation(Animation.easeInOut(duration: 0.15).unlessReduced(reduceMotion)) {
            find.toggle()
        }
    }

    func presentOpenPanel() {
        Self.presentOpenPanel { [weak self] url in
            self?.open(url)
        }
    }

    static func presentOpenPanel(onSelect: @escaping @MainActor (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType(filenameExtension: "md") ?? .plainText,
            UTType(filenameExtension: "markdown") ?? .plainText,
            .folder
        ]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                onSelect(url)
            }
        }
    }

    func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor [weak self] in
                self?.open(url)
            }
        }
        return true
    }
}

extension FocusedValues {
    @Entry var windowModel: WindowModel?
}
