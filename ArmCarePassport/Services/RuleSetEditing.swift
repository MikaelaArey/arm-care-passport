import Foundation
import PitchRules

/// Helpers for the custom rule set editor.
enum RuleSetEditing {
    /// Rest ranges start at 1, run without gaps, never end before they start, and the
    /// last one is open-ended ("and up"). The editor applies this after every change,
    /// so a parent can't create gaps or overlaps.
    static func normalized(_ ranges: [RestRange]) -> [RestRange] {
        guard !ranges.isEmpty else { return [RestRange(minPitches: 1, maxPitches: nil, days: 0)] }
        var result: [RestRange] = []
        var nextMin = 1
        for (index, range) in ranges.enumerated() {
            let isLast = index == ranges.count - 1
            let max = isLast ? nil : Swift.max(range.maxPitches ?? nextMin, nextMin)
            result.append(RestRange(minPitches: nextMin, maxPitches: max, days: range.days))
            nextMin = (max ?? nextMin) + 1
        }
        return result
    }

    /// Adds a range at the end: the old last range is closed 15 pitches after it starts,
    /// and the new one needs one more day of rest.
    static func addingRange(to ranges: [RestRange]) -> [RestRange] {
        var ranges = normalized(ranges)
        let last = ranges[ranges.count - 1]
        ranges[ranges.count - 1].maxPitches = last.minPitches + 14
        ranges.append(RestRange(minPitches: last.minPitches + 15, maxPitches: nil, days: last.days + 1))
        return normalized(ranges)
    }

    static func removingLastRange(from ranges: [RestRange]) -> [RestRange] {
        guard ranges.count > 1 else { return normalized(ranges) }
        return normalized(Array(ranges.dropLast()))
    }

    static func label(minAge: Int, maxAge: Int) -> String {
        minAge == maxAge ? "Age \(minAge)" : "Ages \(minAge)-\(maxAge)"
    }

    /// "1-20 pitches", "66+ pitches"
    static func rangeText(_ range: RestRange) -> String {
        guard let max = range.maxPitches else { return "\(range.minPitches)+ pitches" }
        return "\(range.minPitches)-\(max) pitches"
    }

    /// A new group for the next ages up, copying the oldest group's numbers.
    static func newAgeGroup(after groups: [AgeGroupRule]) -> AgeGroupRule {
        let oldest = groups.max { $0.maxAge < $1.maxAge }
        let minAge = (oldest?.maxAge ?? 8) + 1
        return AgeGroupRule(id: UUID().uuidString, label: label(minAge: minAge, maxAge: minAge + 1),
                            minAge: minAge, maxAge: minAge + 1,
                            dailyMax: oldest?.dailyMax ?? 75,
                            rest: oldest?.rest ?? normalized([]),
                            inningsPer12Months: oldest?.inningsPer12Months)
    }

    /// A new custom set copied from `base`. A base without limits (softball's default)
    /// starts from Pitch Smart's numbers so there's something to edit.
    static func newRuleSet(copying base: RuleSet, sport: Sport, existingNames: [String]) -> RuleSet {
        let source = base.hasLimits && !base.ageGroups.isEmpty ? base : RuleSets.pitchSmart
        var copy = source.duplicated(id: UUID().uuidString,
                                     name: uniqueName(base: "My \(sport.displayName) Rules", existing: existingNames))
        copy.sport = sport
        copy.notes = nil
        copy.ageGroups = copy.ageGroups.map { group in
            var group = group
            group.todo = nil
            return group
        }
        return copy
    }

    static func uniqueName(base: String, existing: [String]) -> String {
        let taken = Set(existing.map { $0.lowercased() })
        guard taken.contains(base.lowercased()) else { return base }
        var number = 2
        while taken.contains("\(base) \(number)".lowercased()) { number += 1 }
        return "\(base) \(number)"
    }
}
