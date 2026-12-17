import SodaCore
import SodaUI
import SwiftUI

struct BlockChrome: ViewModifier {
    let block: MarkdownBlock
    let highlightToken: UUID?

    @Environment(\.reader) private var reader
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(WindowModel.self) private var model

    @State private var isHighlighted = false
    @State private var isHovered = false
    @State private var isButtonHovered = false
    @State private var isPopoverPresented = false
    @State private var editingCommentID: String?

    func body(content: Content) -> some View {
        let comments = model.review.comments(for: block.id)
        let primaryComment = comments.first
        let canComment = model.session.currentFile != nil && model.session.parsed.sourceLines[block.id] != nil
        let showGutterButton = canComment && (isHovered || isButtonHovered || isPopoverPresented || !comments.isEmpty)

        VStack(alignment: .leading, spacing: 6) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(reader.palette.accent.color.opacity(isHighlighted ? 0.14 : 0))
                        .padding(.horizontal, -8)
                        .padding(.vertical, -4)
                }
                .onHover { isHovered = $0 }
                .overlay(alignment: .topTrailing) {
                    if canComment {
                        Button {
                            openEditor(for: primaryComment)
                        } label: {
                            Image(systemName: comments.isEmpty ? "bubble.left" : "bubble.left.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(
                                    comments.isEmpty
                                        ? reader.palette.secondaryText.color
                                        : reader.palette.accent.color
                                )
                                .frame(minWidth: 24, minHeight: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(comments.isEmpty ? "Add Comment" : "Edit Comment")
                        .accessibilityLabel(comments.isEmpty ? "Add comment" : "Edit comment")
                        .accessibilityHidden(!showGutterButton)
                        .opacity(showGutterButton ? 1 : 0)
                        .allowsHitTesting(showGutterButton)
                        // Bridge the gap into the trailing gutter so moving toward the button never drops hover.
                        .padding(.leading, 6)
                        .alignmentGuide(.trailing) { $0[.leading] }
                        .onHover { isButtonHovered = $0 }
                        .popover(isPresented: $isPopoverPresented, arrowEdge: .trailing) {
                            let currentEditing = editingCommentID.flatMap { id in
                                model.review.comments.first(where: { $0.id == id })
                            }
                            ReviewCommentPopover(
                                initialText: currentEditing?.text ?? "",
                                isEditing: editingCommentID != nil,
                                onSave: { draft in
                                    if let id = editingCommentID {
                                        if let fresh = model.review.comments.first(where: { $0.id == id }) {
                                            model.review.updateComment(fresh, text: draft, in: model.session)
                                        }
                                    } else {
                                        model.review.addComment(draft, for: block.id, in: model.session)
                                    }
                                    isPopoverPresented = false
                                    editingCommentID = nil
                                },
                                onResolve: editingCommentID.map { id in
                                    {
                                        if let fresh = model.review.comments.first(where: { $0.id == id }) {
                                            model.review.resolveComment(fresh, in: model.session)
                                        }
                                        isPopoverPresented = false
                                        editingCommentID = nil
                                    }
                                },
                                onCancel: {
                                    isPopoverPresented = false
                                    editingCommentID = nil
                                }
                            )
                            .id(editingCommentID ?? "new-\(block.id)")
                        }
                        .onChange(of: isPopoverPresented) { _, presented in
                            if !presented {
                                editingCommentID = nil
                            }
                        }
                    }
                }
                .contextMenu {
                    if canComment {
                        if let existing = primaryComment {
                            Button("Edit Comment") {
                                openEditor(for: existing)
                            }
                            Button("Resolve Comment", role: .destructive) {
                                model.review.resolveComment(existing, in: model.session)
                            }
                        } else {
                            Button("Add Comment") {
                                openEditor(for: nil)
                            }
                        }
                    }
                }

            ForEach(comments) { comment in
                ReviewCommentCard(
                    comment: comment,
                    palette: reader.palette,
                    onEdit: {
                        openEditor(for: comment)
                    },
                    onResolve: {
                        model.review.resolveComment(comment, in: model.session)
                    }
                )
            }
        }
        .task(id: highlightToken) {
            guard highlightToken != nil else {
                if isHighlighted {
                    setHighlighted(false, animated: true)
                }
                return
            }
            setHighlighted(true, animated: false)
            do {
                try await Task.sleep(for: .seconds(3))
            } catch {
                return
            }
            setHighlighted(false, animated: true)
        }
    }

    private func openEditor(for comment: ReviewComment?) {
        editingCommentID = comment?.id
        isPopoverPresented = true
    }

    private func setHighlighted(_ value: Bool, animated: Bool) {
        if let animation = animated ? Animation.easeOut(duration: 0.4).unlessReduced(reduceMotion) : nil {
            withAnimation(animation) {
                isHighlighted = value
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                isHighlighted = value
            }
        }
    }
}
