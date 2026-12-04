import Foundation
import Testing
@testable import PitchRules

/// The Pitch Smart table exactly as written in the brief. The JSON must match it.
struct ExpectedGroup: Sendable, CustomStringConvertible {
    let id: String
    let minAge: Int
    let maxAge: Int
    let dailyMax: Int
    /// (minPitches, maxPitches or nil for "and up", days)
    let ranges: [(Int, Int?, Int)]
    let innings: Int?

    var description: String { id }

    static let all: [ExpectedGroup] = {
        let young: [(Int, Int?, Int)] = [(1, 20, 0), (21, 35, 1), (36, 50, 2), (51, 65, 3), (66, nil, 4)]
        return [
            ExpectedGroup(id: "7-8", minAge: 7, maxAge: 8, dailyMax: 50,
                          ranges: [(1, 20, 0), (21, 35, 1), (36, 50, 2)], innings: 60),
            ExpectedGroup(id: "9-10", minAge: 9, maxAge: 10, dailyMax: 75, ranges: young, innings: nil),
            ExpectedGroup(id: "11-12", minAge: 11, maxAge: 12, dailyMax: 85, ranges: young, innings: nil),
            ExpectedGroup(id: "13-14", minAge: 13, maxAge: 14, dailyMax: 95, ranges: young, innings: nil),
            ExpectedGroup(id: "15-16", minAge: 15, maxAge: 16, dailyMax: 95,
                          ranges: [(1, 30, 0), (31, 45, 1), (46, 60, 2), (61, 75, 3), (76, nil, 4)], innings: 100),
            ExpectedGroup(id: "17-18", minAge: 17, maxAge: 18, dailyMax: 105,
                          ranges: [(1, 30, 0), (31, 45, 1), (46, 60, 2), (61, 80, 3), (81, nil, 4)], innings: 100),
            ExpectedGroup(id: "19-22", minAge: 19, maxAge: 22, dailyMax: 120,
                          ranges: [(1, 30, 0), (31, 45, 1), (46, 60, 2), (61, 80, 3), (81, 105, 4), (106, nil, 5)],
                          innings: nil),
        ]
    }()

    /// Every (pitches, expected rest days) pair at the edge of a range, plus a value well past the end.
    var boundaryCases: [(pitches: Int, days: Int)] {
        var cases: [(Int, Int)] = []
        for (min, max, days) in ranges {
            cases.append((min, days))
            if let max { cases.append((max, days)) }
        }
        let last = ranges.last!
        cases.append(((last.1 ?? last.0) + 40, last.2))
        return cases
    }
}

let pitchSmart = try! BuiltInRules.pitchSmart()

struct BoundaryCase: Sendable, CustomStringConvertible {
    let group: String
    let pitches: Int
    let days: Int
    var description: String { "\(group): \(pitches) pitches -> \(days) days" }

    static let all: [BoundaryCase] = ExpectedGroup.all.flatMap { group in
        group.boundaryCases.map { BoundaryCase(group: group.id, pitches: $0.pitches, days: $0.days) }
    }
}

@Suite("Pitch Smart JSON")
struct RuleTableTests {
    @Test func loadsVersionAndSource() throws {
        #expect(pitchSmart.version == 1)
        #expect(pitchSmart.source == "https://www.mlb.com/pitch-smart")
        #expect(pitchSmart.sport == .baseball)
        #expect(pitchSmart.hasLimits)
        #expect(pitchSmart.maxConsecutiveGameDays == 2)
        #expect(pitchSmart.countedOutingTypes == [.game, .showcase])
        #expect(pitchSmart.ageGroups.map(\.id) == ExpectedGroup.all.map(\.id))
        #expect(pitchSmart.validate().isEmpty)
    }

    @Test(arguments: ExpectedGroup.all)
    func groupMatchesBrief(_ expected: ExpectedGroup) throws {
        let group = try #require(pitchSmart.ageGroup(id: expected.id))
        #expect(group.minAge == expected.minAge)
        #expect(group.maxAge == expected.maxAge)
        #expect(group.dailyMax == expected.dailyMax)
        #expect(group.inningsPer12Months == expected.innings)
        #expect(group.rest.count == expected.ranges.count)
        for (range, want) in zip(group.rest, expected.ranges) {
            #expect(range.minPitches == want.0)
            #expect(range.maxPitches == want.1)
            #expect(range.days == want.2)
        }
        if expected.innings == nil {
            #expect(group.todo?.contains("TODO") == true)
        }
    }

    @Test(arguments: BoundaryCase.all)
    func restDaysAtEveryBoundary(_ c: BoundaryCase) throws {
        let group = try #require(pitchSmart.ageGroup(id: c.group))
        #expect(group.restDays(forPitches: c.pitches) == c.days)
    }

    @Test func namedBoundariesForAges9to10() throws {
        let group = try #require(pitchSmart.ageGroup(id: "9-10"))
        #expect(group.restDays(forPitches: 20) == 0)
        #expect(group.restDays(forPitches: 21) == 1)
        #expect(group.restDays(forPitches: 35) == 1)
        #expect(group.restDays(forPitches: 36) == 2)
        #expect(group.restDays(forPitches: 50) == 2)
        #expect(group.restDays(forPitches: 51) == 3)
        #expect(group.restDays(forPitches: 65) == 3)
        #expect(group.restDays(forPitches: 66) == 4)
    }

    @Test func namedBoundariesForAges15to22() throws {
        let g15 = try #require(pitchSmart.ageGroup(id: "15-16"))
        #expect(g15.restDays(forPitches: 30) == 0)
        #expect(g15.restDays(forPitches: 31) == 1)
        #expect(g15.restDays(forPitches: 75) == 3)
        #expect(g15.restDays(forPitches: 76) == 4)
        let g17 = try #require(pitchSmart.ageGroup(id: "17-18"))
        #expect(g17.restDays(forPitches: 80) == 3)
        #expect(g17.restDays(forPitches: 81) == 4)
        let g19 = try #require(pitchSmart.ageGroup(id: "19-22"))
        #expect(g19.restDays(forPitches: 105) == 4)
        #expect(g19.restDays(forPitches: 106) == 5)
    }

    @Test func overLimitDayUsesLongestRest() throws {
        let group = try #require(pitchSmart.ageGroup(id: "7-8"))
        #expect(group.restDays(forPitches: 51) == 2)
        #expect(group.restDays(forPitches: 0) == 0)
    }

    @Test func softballHasNoLimits() throws {
        let softball = try BuiltInRules.softballDefault()
        #expect(softball.sport == .softball)
        #expect(!softball.hasLimits)
        #expect(softball.ageGroups.isEmpty)
        #expect(softball.validate().isEmpty)
        #expect(try BuiltInRules.defaultRuleSet(for: .softball) == softball)
        #expect(try BuiltInRules.defaultRuleSet(for: .baseball) == pitchSmart)
    }

    @Test func roundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(pitchSmart)
        #expect(try BuiltInRules.decode(data) == pitchSmart)
    }
}

@Suite("Age groups")
struct AgeGroupTests {
    @Test(arguments: [(5, "7-8"), (6, "7-8"), (7, "7-8"), (8, "7-8"), (9, "9-10"), (10, "9-10"),
                      (11, "11-12"), (12, "11-12"), (13, "13-14"), (14, "13-14"), (15, "15-16"),
                      (16, "15-16"), (17, "17-18"), (18, "17-18"), (19, "19-22"), (22, "19-22")])
    func suggestedGroup(age: Int, id: String) {
        #expect(pitchSmart.ageGroup(forAge: age)?.id == id)
    }

    @Test func olderThan22HasNoGroup() {
        #expect(pitchSmart.ageGroup(forAge: 23) == nil)
    }

    @Test func ageTurnsOverOnBirthday() {
        let birth = DayStamp(year: 2016, month: 6, day: 15)
        #expect(Age.years(birth: birth, on: DayStamp(year: 2026, month: 6, day: 14)) == 9)
        #expect(Age.years(birth: birth, on: DayStamp(year: 2026, month: 6, day: 15)) == 10)
    }

    @Test func leapDayBirthday() {
        let birth = DayStamp(year: 2016, month: 2, day: 29)
        #expect(Age.years(birth: birth, on: DayStamp(year: 2025, month: 2, day: 28)) == 8)
        #expect(Age.years(birth: birth, on: DayStamp(year: 2025, month: 3, day: 1)) == 9)
    }
}

@Suite("Rule set validation")
struct ValidationTests {
    func group(_ rest: [RestRange], id: String = "g", minAge: Int = 9, maxAge: Int = 10) -> AgeGroupRule {
        AgeGroupRule(id: id, label: id, minAge: minAge, maxAge: maxAge, dailyMax: 75, rest: rest)
    }

    func rules(_ groups: [AgeGroupRule]) -> RuleSet {
        pitchSmart.duplicated(id: "custom", name: "Custom").with(groups)
    }

    @Test func duplicateDropsSourceAndKeepsNumbers() {
        let copy = pitchSmart.duplicated(id: "league", name: "My League")
        #expect(copy.id == "league")
        #expect(copy.name == "My League")
        #expect(copy.source == nil)
        #expect(copy.ageGroups == pitchSmart.ageGroups)
    }

    @Test func catchesGap() {
        let r = rules([group([RestRange(minPitches: 1, maxPitches: 20, days: 0),
                              RestRange(minPitches: 22, maxPitches: nil, days: 1)])])
        #expect(r.validate() == [.gapOrOverlap(group: "g", afterPitches: 20)])
    }

    @Test func catchesOverlap() {
        let r = rules([group([RestRange(minPitches: 1, maxPitches: 20, days: 0),
                              RestRange(minPitches: 20, maxPitches: nil, days: 1)])])
        #expect(r.validate() == [.gapOrOverlap(group: "g", afterPitches: 20)])
    }

    @Test func catchesFirstRangeAndOpenRange() {
        let r = rules([group([RestRange(minPitches: 5, maxPitches: nil, days: 0),
                              RestRange(minPitches: 21, maxPitches: 30, days: 1)])])
        #expect(r.validate() == [.firstRangeNotAtOne(group: "g"), .openRangeNotLast(group: "g")])
    }

    @Test func catchesDecreasingRestAndOverlappingAges() {
        let r = rules([
            group([RestRange(minPitches: 1, maxPitches: 20, days: 2),
                   RestRange(minPitches: 21, maxPitches: nil, days: 1)], id: "a"),
            group([RestRange(minPitches: 1, maxPitches: nil, days: 0)], id: "b", minAge: 10, maxAge: 12),
        ])
        #expect(r.validate() == [.restDaysDecrease(group: "a", atPitches: 21), .overlappingAges("a", "b")])
    }
}

extension RuleSet {
    func with(_ groups: [AgeGroupRule]) -> RuleSet {
        var copy = self
        copy.ageGroups = groups
        return copy
    }
}
