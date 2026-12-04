import Foundation
import Observation

/// What this copy of the app is allowed to do. Every paid feature checks here.
/// v1 is free, so everything is unlocked. A later StoreKit 2 one-time "Family"
/// purchase only needs to set `hasFamilyUnlock` from the user's transactions.
@Observable
final class Entitlements {
    /// Players allowed without the Family unlock (only used once the unlock exists).
    static let freePlayerLimit = 1

    var hasFamilyUnlock: Bool

    init(hasFamilyUnlock: Bool = true) {
        self.hasFamilyUnlock = hasFamilyUnlock
    }

    /// nil = unlimited.
    var maxPlayers: Int? { hasFamilyUnlock ? nil : Self.freePlayerLimit }

    var canExportCSV: Bool { hasFamilyUnlock }

    func canAddPlayer(currentCount: Int) -> Bool {
        guard let maxPlayers else { return true }
        return currentCount < maxPlayers
    }
}
