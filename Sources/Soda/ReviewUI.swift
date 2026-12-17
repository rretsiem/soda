import Observation
import SwiftUI

@MainActor
@Observable
final class ReviewState {}

struct ReviewCommands: Commands {
    var body: some Commands {
        EmptyCommands()
    }
}
