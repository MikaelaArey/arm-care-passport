import Foundation
import PitchRules

/// Finds the rule set that applies to a player.
enum RuleSets {
    static let pitchSmart: RuleSet = load(BuiltInRules.pitchSmart)
    static let softball: RuleSet = load(BuiltInRules.softballDefault)

    static func builtIn(for sport: Sport) -> RuleSet {
        switch sport {
        case .baseball: pitchSmart
        case .softball: softball
        }
    }

    /// The player's custom set if it still exists, otherwise the built-in default for their sport.
    static func resolve(for player: Player, custom: [CustomRuleSet]) -> RuleSet {
        if let id = player.customRuleSetID, let set = custom.first(where: { $0.id == id }) {
            return set.definition
        }
        return builtIn(for: player.sport)
    }

    private static func load(_ loader: () throws -> RuleSet) -> RuleSet {
        do {
            return try loader()
        } catch {
            fatalError("Bundled rule set is missing or invalid: \(error)")
        }
    }
}
