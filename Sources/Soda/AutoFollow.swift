import Observation

@MainActor
@Observable
final class AutoFollowState {
    var override: Bool?
    var pausedByUser = false

    func isEffective(defaultEnabled: Bool) -> Bool {
        (override ?? defaultEnabled) && !pausedByUser
    }

    func toggle(defaultEnabled: Bool) {
        override = !isEffective(defaultEnabled: defaultEnabled)
        pausedByUser = false
    }
}
