import Foundation
import Testing
import PitchRules
@testable import ArmCarePassport

/// Thursday, Dec 3, 2026.
private let thursday = DayStamp(year: 2026, month: 12, day: 3)
private func day(_ offset: Int) -> DayStamp { thursday.adding(days: offset) }

private func status(_ records: [OutingRecord], group: String? = "9-10", age: Int = 10,
                    rules: RuleSet = RuleSets.pitchSmart) -> StatusSummary {
    PlayerStatus(name: "Ava", age: age, records: records, ruleSet: rules,
                 ageGroup: group.flatMap { rules.ageGroup(id: $0) }, today: thursday).summary
}

private func game(_ d: DayStamp, _ pitches: Int, outs: Int = 0, soreness: Int? = nil) -> OutingRecord {
    OutingRecord(day: d, pitches: pitches, outs: outs, type: .game, soreness: soreness)
}

@Suite("Status wording")
struct StatusTextTests {
    @Test func ready() {
        let s = status([])
        #expect(s.tone == .ready)
        #expect(s.label == "Ready")
        #expect(s.headline == "Up to 75 pitches today")
        #expect(s.details == ["Within Pitch Smart guidelines"])
        #expect(s.hints.first == "Up to 20: can pitch again tomorrow")
        #expect(s.warnings.isEmpty)
    }

    @Test func readyAfterPitchingToday() {
        let s = status([game(thursday, 30)])
        #expect(s.headline == "Up to 45 pitches today")
        #expect(s.details == ["Already threw 30 today", "Within Pitch Smart guidelines"])
        #expect(s.hints.first == "Up to 5 more: can pitch again Sat, Dec 5")
    }

    @Test func restWithReason() {
        // 52 pitches on Tue, Dec 1 -> 3 days rest -> eligible Sat, Dec 5.
        let s = status([game(day(-2), 52)])
        #expect(s.tone == .rest)
        #expect(s.label == "Rest")
        #expect(s.headline == "Rest until Sat, Dec 5")
        #expect(s.details == ["52 pitches on Tue, Dec 1 needs 3 days rest", "Can pitch again that day."])
        #expect(s.hints.isEmpty)
    }

    @Test func restAfterTwoDaysInARow() {
        let s = status([game(day(-2), 10), game(day(-1), 10)])
        #expect(s.headline == "Rest until Fri, Dec 4")
        #expect(s.details.first == "Pitched in games 2 days in a row")
        // The blocked day is today, so there's no separate warning repeating it.
        #expect(s.warnings.isEmpty)
    }

    @Test func warnsAboutTomorrowAfterSecondDay() {
        let s = status([game(day(-1), 10), game(thursday, 10)])
        #expect(s.tone == .ready)
        #expect(s.warnings == ["Pitched 2 days in a row: can't pitch tomorrow"])
    }

    @Test func inningsWarnings() {
        // Ages 7-8: limit 60.
        #expect(status([game(day(-20), 30, outs: 150)], group: "7-8").warnings
            == ["50 of 60 innings used in the last 12 months"])
        #expect(status([game(day(-20), 30, outs: 180)], group: "7-8").warnings
            == ["Reached the 60-inning limit for the last 12 months"])
    }

    @Test func sorenessLevels() {
        let mild = status([game(day(-1), 10, soreness: 1)])
        #expect(mild.warnings == ["Soreness 1 (a little tight) logged yesterday"])
        #expect(mild.checkArm == nil)

        let sore = status([game(day(-1), 10, soreness: 2)])
        #expect(sore.checkArm == "Soreness 2 logged yesterday. Any arm pain means stop throwing and see a doctor.")
        #expect(sore.tone == .ready) // soreness never changes the status itself
    }

    @Test func noLimits() {
        let softball = status([game(day(-1), 90)], group: nil, rules: RuleSets.softball)
        #expect(softball.tone == .neutral)
        #expect(softball.label == "No limits")
        #expect(softball.headline == "No official limits")

        let older = status([], group: nil, age: 23)
        #expect(older.headline == "No Pitch Smart limits for age 23")
    }

    @Test func customSetUsesItsOwnName() {
        let league = RuleSets.pitchSmart.duplicated(id: "league", name: "Metro League")
        #expect(status([], rules: league).details == ["Within Metro League guidelines"])
    }

    @Test func spokenSummary() {
        #expect(status([]).spoken(name: "Ava") == "Ava. Ready. Up to 75 pitches today. Within Pitch Smart guidelines")
    }

    /// The app must never call a status "safe".
    @Test func neverSaysSafe() {
        let cases: [StatusSummary] = [
            status([]), status([game(thursday, 30)]), status([game(day(-2), 52)]),
            status([game(day(-2), 10), game(day(-1), 10)]), status([game(day(-1), 10), game(thursday, 10)]),
            status([game(day(-1), 10, soreness: 3)]), status([game(day(-20), 30, outs: 180)], group: "7-8"),
            status([], group: nil, rules: RuleSets.softball), status([], group: nil, age: 23),
        ]
        for summary in cases {
            let text = summary.spoken(name: "Ava") + summary.hints.joined()
            #expect(!text.localizedCaseInsensitiveContains("safe"), "\(text)")
        }
    }
}
