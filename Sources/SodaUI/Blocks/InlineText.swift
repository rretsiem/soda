import SodaCore
import SwiftUI

public struct InlineText: View {
    let content: AttributedString
    let runID: String
    let fontSize: CGFloat?

    @Environment(\.reader) private var reader

    public init(_ content: AttributedString, runID: String, fontSize: CGFloat? = nil) {
        self.content = content
        self.runID = runID
        self.fontSize = fontSize
    }

    public var body: some View {
        #if os(macOS)
        if isEntirelyLink {
            Text(styledContent)
                .pointerStyle(.link)
        } else {
            Text(styledContent)
        }
        #else
        Text(styledContent)
        #endif
    }

    private var isEntirelyLink: Bool {
        var sawNonWhitespace = false
        for run in content.runs {
            let slice = content[run.range].characters
            if slice.allSatisfy(\.isWhitespace) { continue }
            sawNonWhitespace = true
            if run.link == nil { return false }
        }
        return sawNonWhitespace
    }

    private var styledContent: AttributedString {
        var copy = content
        var inlineCodeFont: Font?
        for run in copy.runs {
            let range = run.range
            if run.inlinePresentationIntent?.contains(.code) == true {
                let font = inlineCodeFont ?? {
                    let baseSize = fontSize ?? (Typography.bodySize * reader.fontScale)
                    let resolved = reader.typography.inlineCodeFont(surroundingSize: baseSize)
                    inlineCodeFont = resolved
                    return resolved
                }()
                copy[range].font = font
                copy[range].backgroundColor = reader.palette.codeBackground.color
            }
            if run.link != nil {
                copy[range].foregroundColor = reader.palette.accent.color
                copy[range].underlineStyle = .single
            }
        }
        // Apply find highlights after inline styling so match backgrounds override inline code tint.
        return reader.highlight(copy, runID)
    }
}
