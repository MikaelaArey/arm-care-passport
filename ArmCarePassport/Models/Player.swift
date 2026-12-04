import Foundation
import SwiftData
import PitchRules

@Model
final class Player {
    var id: UUID = UUID()
    var name: String = ""
    /// "yyyy-MM-dd", so the birthday never shifts with time zones.
    var birthDayKey: String = ""
    var sportRaw: String = Sport.baseball.rawValue
    /// Parent's choice of age group; nil = use the one suggested from the birth date.
    var ageGroupOverrideID: String?
    @Attribute(.externalStorage) var photoData: Data?
    /// A CustomRuleSet's id; nil = the built-in default for the sport.
    var customRuleSetID: UUID?
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Outing.player)
    var outings: [Outing] = []

    init(name: String, birthDay: DayStamp, sport: Sport) {
        self.name = name
        self.birthDayKey = birthDay.key
        self.sportRaw = sport.rawValue
    }

    var sport: Sport {
        get { Sport(rawValue: sportRaw) ?? .baseball }
        set { sportRaw = newValue.rawValue }
    }

    var birthDay: DayStamp {
        get { DayStamp(birthDayKey) ?? DayStamp(createdAt) }
        set { birthDayKey = newValue.key }
    }

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    func age(on day: DayStamp = .today()) -> Int {
        Age.years(birth: birthDay, on: day)
    }

    /// The override if it still exists in the rule set, otherwise the suggestion from age.
    func ageGroup(in ruleSet: RuleSet, on day: DayStamp = .today()) -> AgeGroupRule? {
        if let id = ageGroupOverrideID, let group = ruleSet.ageGroup(id: id) {
            return group
        }
        return ruleSet.ageGroup(forAge: age(on: day))
    }

    var records: [OutingRecord] {
        outings.map(\.record)
    }
}
