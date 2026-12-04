import Foundation
import SwiftData
import PitchRules

/// A parent-made rule set (e.g. their league's mandatory rules), stored in the same
/// shape as Rules/pitchsmart.json. The built-in sets are never stored here.
@Model
final class CustomRuleSet {
    var id: UUID = UUID()
    var definitionData: Data = Data()
    var createdAt: Date = Date()

    init(definition: RuleSet) {
        self.id = UUID(uuidString: definition.id) ?? UUID()
        self.definition = definition
    }

    var definition: RuleSet {
        get {
            (try? BuiltInRules.decode(definitionData))
                ?? RuleSet(version: 1, id: id.uuidString, name: "Custom", source: nil, sport: .baseball,
                           hasLimits: false, countedOutingTypes: [.game, .showcase],
                           maxConsecutiveGameDays: nil, ageGroups: [])
        }
        set {
            var value = newValue
            value.id = id.uuidString
            definitionData = (try? JSONEncoder().encode(value)) ?? Data()
        }
    }

    var name: String { definition.name }
}
