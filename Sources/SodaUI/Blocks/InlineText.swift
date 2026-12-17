import SodaCore
import SwiftUI

public struct InlineText: View {
    let content: AttributedString
    let runID: String

    @Environment(\.reader) private var reader

    public init(_ content: AttributedString, runID: String) {
        self.content = content
        self.runID = runID
    }

    public var body: some View {
        Text(reader.highlight(content, runID))
    }
}
