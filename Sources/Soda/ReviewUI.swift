import AppKit
import Observation
import SodaCore
import SodaUI
import SwiftUI

@MainActor
@Observable
final class ReviewState {
    var comments: [ReviewComment] = []
    var showClearConfirmation = false
    var didCopyFeedback = false

    private var commentsByBlock: [String: [ReviewComment]] = [:]
    private var copyResetTask: Task<Void, Never>?

    func sync(source: String, sourceLines: [String: ClosedRange<Int>]) {
        let extracted = ReviewComments.extract(from: source, sourceLines: sourceLines)
        comments = extracted
        commentsByBlock = Dictionary(grouping: extracted.compactMap { comment -> (String, ReviewComment)? in
            guard let blockID = comment.blockID else { return nil }
            return (blockID, comment)
        }, by: \.0).mapValues { $0.map(\.1) }
    }

    func comments(for blockID: String) -> [ReviewComment] {
        commentsByBlock[blockID] ?? []
    }

    func addComment(_ text: String, for blockID: String, in session: DocumentSession) {
        guard let blockRange = session.parsed.sourceLines[blockID] else { return }
        let insertionLine = comments(for: blockID).last?.lineRange.upperBound ?? blockRange.upperBound
        guard let updated = ReviewComments.insert(comment: text, afterLine: insertionLine, in: session.rawSource) else {
            return
        }
        session.applyInlineEdit(updated, errorPrefix: "Could not save review comment")
        sync(source: session.rawSource, sourceLines: session.parsed.sourceLines)
    }

    func updateComment(_ comment: ReviewComment, text: String, in session: DocumentSession) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            resolveComment(comment, in: session)
            return
        }
        guard let updated = ReviewComments.update(comment: comment, newText: text, in: session.rawSource) else {
            return
        }
        session.applyInlineEdit(updated, errorPrefix: "Could not update review comment")
        sync(source: session.rawSource, sourceLines: session.parsed.sourceLines)
    }

    func resolveComment(_ comment: ReviewComment, in session: DocumentSession) {
        guard let updated = ReviewComments.remove(comment: comment, in: session.rawSource) else {
            return
        }
        session.applyInlineEdit(updated, errorPrefix: "Could not remove review comment")
        sync(source: session.rawSource, sourceLines: session.parsed.sourceLines)
    }

    func clearAll(in session: DocumentSession) {
        let updated = ReviewComments.removeAll(in: session.rawSource, sourceLines: session.parsed.sourceLines)
        guard updated != session.rawSource else { return }
        session.applyInlineEdit(updated, errorPrefix: "Could not clear review comments")
        sync(source: session.rawSource, sourceLines: session.parsed.sourceLines)
    }

    func copyFeedback(from session: DocumentSession) {
        guard let file = session.currentFile, !comments.isEmpty else { return }
        let formatted = ReviewFeedback.format(
            fileName: file.lastPathComponent,
            path: file.path,
            comments: comments,
            sourceLines: session.parsed.sourceLines,
            source: session.rawSource
        )
        guard !formatted.isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(formatted, forType: .string)

        let label = comments.count == 1 ? "1 comment" : "\(comments.count) comments"
        AccessibilityNotification.Announcement("Copied review feedback for \(label)").post()

        copyResetTask?.cancel()
        didCopyFeedback = true
        copyResetTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.didCopyFeedback = false
        }
    }
}

struct ReviewCommands: Commands {
    @FocusedValue(\.windowModel) private var model

    var body: some Commands {
        CommandMenu("Review") {
            let hasComments = !(model?.review.comments.isEmpty ?? true)

            Button("Copy Feedback for Agent") {
                if let model {
                    model.review.copyFeedback(from: model.session)
                }
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(!hasComments)

            Divider()

            Button("Clear All Comments…") {
                model?.review.showClearConfirmation = true
            }
            .disabled(!hasComments)
        }
    }
}

struct ReviewCommentPopover: View {
    let initialText: String
    let isEditing: Bool
    let onSave: (String) -> Void
    let onResolve: (() -> Void)?
    let onCancel: () -> Void

    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(
        initialText: String,
        isEditing: Bool,
        onSave: @escaping (String) -> Void,
        onResolve: (() -> Void)?,
        onCancel: @escaping () -> Void
    ) {
        self.initialText = initialText
        self.isEditing = isEditing
        self.onSave = onSave
        self.onResolve = onResolve
        self.onCancel = onCancel
        _draft = State(initialValue: initialText)
    }

    private var canSave: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isEditing ? "Edit Comment" : "Add Comment")
                .font(.system(size: 12, weight: .semibold))

            TextEditor(text: $draft)
                .font(.system(size: 13))
                .focused($isFocused)
                .frame(minHeight: 72, maxHeight: 140)
                .padding(4)
                .scrollContentBackground(.hidden)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 1)
                }

            HStack(spacing: 8) {
                if let onResolve {
                    Button("Resolve", role: .destructive) {
                        onResolve()
                    }
                    .controlSize(.small)
                }

                Spacer()

                Button("Cancel") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)
                .controlSize(.small)

                Button("Save") {
                    onSave(draft)
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!canSave)
            }
        }
        .padding(12)
        .frame(width: 280)
        .onAppear {
            draft = initialText
            isFocused = true
        }
    }
}

struct ReviewCommentCard: View {
    let comment: ReviewComment
    let palette: ThemePalette
    let onEdit: () -> Void
    let onResolve: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "bubble.left.fill")
                .font(.system(size: 10))
                .foregroundStyle(palette.accent.color)
                .accessibilityHidden(true)

            Text(comment.text)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.text.color)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                Button("Edit", action: onEdit)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryText.color)
                    .accessibilityLabel("Edit review comment")

                Button("Resolve", action: onResolve)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryText.color)
                    .accessibilityLabel("Resolve review comment")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(palette.accent.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(palette.accent.color.opacity(0.24), lineWidth: 1)
        }
    }
}
