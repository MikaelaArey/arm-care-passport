import Foundation
import SwiftData
import Testing
import PitchRules
@testable import ArmCarePassport

@Suite("Calendar grid")
struct CalendarGridTests {
    @Test func sundayStartWeek() {
        // Dec 1, 2026 is a Tuesday: two blanks (Sun, Mon) before it.
        let cells = History.calendarCells(for: MonthStamp(year: 2026, month: 12), firstWeekday: 1)
        #expect(cells.prefix(2).allSatisfy { $0 == nil })
        #expect(cells[2] == DayStamp(year: 2026, month: 12, day: 1))
        #expect(cells.compactMap { $0 }.count == 31)
    }

    @Test func mondayStartWeek() {
        let cells = History.calendarCells(for: MonthStamp(year: 2026, month: 12), firstWeekday: 2)
        #expect(cells[0] == nil)
        #expect(cells[1] == DayStamp(year: 2026, month: 12, day: 1))
        // Mar 1, 2026 is a Sunday: last column when weeks start Monday.
        #expect(History.calendarCells(for: MonthStamp(year: 2026, month: 3), firstWeekday: 2).prefix(6).allSatisfy { $0 == nil })
    }
}

@MainActor
@Suite("History totals")
struct HistoryTotalsTests {
    let container: ModelContainer
    let player: Player

    init() throws {
        container = try ModelContainer(for: Player.self, Outing.self, CustomRuleSet.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        player = Player(name: "Ava", birthDay: DayStamp(year: 2016, month: 1, day: 1), sport: .baseball)
        container.mainContext.insert(player)
    }

    @discardableResult
    private func add(_ day: String, _ team: String, _ pitches: Int, outs: Int = 0, type: OutingType = .game) -> Outing {
        let outing = Outing(day: DayStamp(day)!, teamName: team, pitches: pitches, outs: outs, type: type)
        container.mainContext.insert(outing)
        outing.player = player
        return outing
    }

    @Test func dayTotalsAddUpAndFlagCountedDays() {
        add("2026-05-04", "Thunder", 30)
        add("2026-05-04", "Thunder", 15, type: .bullpen)
        add("2026-05-05", "School", 25, type: .bullpen)
        let totals = History.dayTotals(player.outings, ruleSet: RuleSets.pitchSmart)
        #expect(totals[DayStamp("2026-05-04")!] == History.DayTotal(pitches: 45, counted: true))
        #expect(totals[DayStamp("2026-05-05")!] == History.DayTotal(pitches: 25, counted: false))
    }

    @Test func teamTotalsGroupIgnoringCaseAndSortByPitches() {
        add("2026-05-01", "Thunder 10U", 40, outs: 9)
        add("2026-05-02", "Thunder 10U", 10, outs: 3)
        add("2026-05-08", "thunder 10u ", 30, outs: 6)
        add("2026-05-03", "School", 50, outs: 12)
        add("2026-05-04", "", 20)
        let teams = History.teamTotals(player.outings)
        // Most-used spelling wins over the newest one.
        #expect(teams.map(\.team) == ["Thunder 10U", "School", "No team"])
        #expect(teams[0].totals.pitches == 80)
        #expect(teams[0].totals.outings == 3)
        #expect(teams[0].totals.inningsText == "6")
    }

    @Test func seasonsIncludeCurrentYear() {
        add("2024-06-01", "A", 10)
        add("2025-06-01", "A", 10)
        #expect(History.seasons(player.outings, currentYear: 2026) == [2026, 2025, 2024])
    }
}

@Suite("Rule set editing")
struct RuleSetEditingTests {
    private func r(_ min: Int, _ max: Int?, _ days: Int) -> RestRange {
        RestRange(minPitches: min, maxPitches: max, days: days)
    }

    @Test func normalizedFillsGapsAndOpensLastRange() {
        let messy = [r(5, 20, 0), r(30, 10, 1), r(40, 50, 2)]
        #expect(RuleSetEditing.normalized(messy) == [r(1, 20, 0), r(21, 21, 1), r(22, nil, 2)])
        #expect(RuleSetEditing.normalized([]) == [r(1, nil, 0)])
    }

    @Test func normalizedKeepsPitchSmartEquivalent() {
        for group in RuleSets.pitchSmart.ageGroups {
            let normalized = RuleSetEditing.normalized(group.rest)
            for pitches in 1...130 {
                var copy = group
                copy.rest = normalized
                #expect(copy.restDays(forPitches: pitches) == group.restDays(forPitches: pitches), "\(group.id) \(pitches)")
            }
        }
    }

    @Test func addAndRemoveRanges() {
        let start = [r(1, 20, 0), r(21, nil, 1)]
        let added = RuleSetEditing.addingRange(to: start)
        #expect(added == [r(1, 20, 0), r(21, 35, 1), r(36, nil, 2)])
        #expect(RuleSetEditing.removingLastRange(from: added) == start)
        #expect(RuleSetEditing.removingLastRange(from: [r(1, nil, 0)]) == [r(1, nil, 0)])
    }

    @Test func newSoftballSetStartsFromPitchSmartNumbers() {
        let set = RuleSetEditing.newRuleSet(copying: RuleSets.softball, sport: .softball, existingNames: [])
        #expect(set.sport == .softball)
        #expect(set.hasLimits)
        #expect(set.name == "My Softball Rules")
        #expect(set.ageGroups.map(\.dailyMax) == RuleSets.pitchSmart.ageGroups.map(\.dailyMax))
        #expect(set.ageGroups.allSatisfy { $0.todo == nil })
        #expect(set.source == nil)
        #expect(set.validate().isEmpty)
    }

    @Test func uniqueNames() {
        #expect(RuleSetEditing.uniqueName(base: "My Baseball Rules", existing: ["my baseball rules"]) == "My Baseball Rules 2")
        #expect(RuleSetEditing.uniqueName(base: "X", existing: ["X", "X 2"]) == "X 3")
    }

    @Test func newAgeGroupFollowsOldest() {
        let group = RuleSetEditing.newAgeGroup(after: RuleSets.pitchSmart.ageGroups)
        #expect(group.minAge == 23)
        #expect(group.label == "Ages 23-24")
        #expect(group.dailyMax == 120)
        var set = RuleSets.pitchSmart.duplicated(id: "x", name: "X")
        set.ageGroups.append(group)
        #expect(set.validate().isEmpty)
    }

    @Test func labelsAndRangeText() {
        #expect(RuleSetEditing.label(minAge: 9, maxAge: 10) == "Ages 9-10")
        #expect(RuleSetEditing.label(minAge: 12, maxAge: 12) == "Age 12")
        #expect(RuleSetEditing.rangeText(r(1, 20, 0)) == "1-20 pitches")
        #expect(RuleSetEditing.rangeText(r(66, nil, 4)) == "66+ pitches")
    }
}
