import Testing
@testable import PitchRules

/// Monday, May 4, 2026.
let monday = DayStamp(year: 2026, month: 5, day: 4)

func day(_ offset: Int) -> DayStamp { monday.adding(days: offset) }

func evaluate(_ outings: [OutingRecord], today: DayStamp, group: String? = "9-10",
              rules: RuleSet = pitchSmart) -> Evaluation {
    PitchingEngine.evaluate(outings: outings, today: today, ruleSet: rules,
                            ageGroup: group.flatMap { rules.ageGroup(id: $0) })
}

func game(_ d: DayStamp, _ pitches: Int, outs: Int = 0, soreness: Int? = nil) -> OutingRecord {
    OutingRecord(day: d, pitches: pitches, outs: outs, type: .game, soreness: soreness)
}

extension PitchStatus {
    var restUntil: DayStamp? {
        if case .rest(let until, _) = self { return until }
        return nil
    }
    var reasons: [RestReason] {
        if case .rest(_, let reasons) = self { return reasons }
        return []
    }
    var maxPitches: Int? {
        if case .ready(let max, _, _) = self { return max }
        return nil
    }
    var hints: [RestHint] {
        if case .ready(_, _, let hints) = self { return hints }
        return []
    }
}

@Suite("Rest days")
struct RestDayTests {
    /// "N days rest" = N full days off; eligible again on outing day + N + 1. Checked at every boundary.
    @Test(arguments: BoundaryCase.all)
    func eligibleAgainOnDayAfterRest(_ c: BoundaryCase) {
        let outings = [game(monday, c.pitches)]
        if c.days > 0 {
            let lastRestDay = evaluate(outings, today: day(c.days), group: c.group).status
            #expect(lastRestDay.restUntil == day(c.days + 1))
        }
        let eligible = evaluate(outings, today: day(c.days + 1), group: c.group).status
        #expect(eligible.maxPitches == pitchSmart.ageGroup(id: c.group)!.dailyMax)
    }

    @Test func twentyVersusTwentyOne() {
        #expect(evaluate([game(monday, 20)], today: day(1)).status.maxPitches == 75)
        let status = evaluate([game(monday, 21)], today: day(1)).status
        #expect(status.restUntil == day(2))
        #expect(status.reasons == [.restDays(day: monday, pitches: 21, days: 1)])
    }

    @Test func thirtyFiveVersusThirtySix() {
        #expect(evaluate([game(monday, 35)], today: day(2)).status.maxPitches == 75)
        #expect(evaluate([game(monday, 36)], today: day(2)).status.restUntil == day(3))
    }

    @Test func noOutingsMeansFullDailyMax() {
        let status = evaluate([], today: monday).status
        guard case .ready(let max, let pitched, _) = status else { Issue.record("not ready"); return }
        #expect(max == 75)
        #expect(pitched == 0)
    }

    @Test func latestRestDateWins() {
        // Sat 30 pitches -> eligible Mon. Mon 60 pitches -> eligible Fri.
        let outings = [game(day(-2), 30), game(monday, 60)]
        let status = evaluate(outings, today: day(1)).status
        #expect(status.restUntil == day(4))
        #expect(status.reasons == [.restDays(day: monday, pitches: 60, days: 3)])
    }

    @Test func pitchingDuringRestExtendsIt() {
        // Mon 70 -> eligible Sat. Logged 30 on Wed anyway -> Wed needs 1 day -> Fri. Sat still wins.
        let outings = [game(monday, 70), game(day(2), 30)]
        #expect(evaluate(outings, today: day(2)).status.restUntil == day(5))
    }

    @Test func futureOutingsIgnored() {
        #expect(evaluate([game(day(1), 75)], today: monday).status.maxPitches == 75)
    }
}

@Suite("Same-day outings")
struct SameDayTests {
    @Test func outingsOnOneDayAddUp() {
        // 15 + 10 = 25 -> 1 day rest, even though each alone would need 0.
        let status = evaluate([game(monday, 15), game(monday, 10)], today: day(1)).status
        #expect(status.restUntil == day(2))
        #expect(status.reasons == [.restDays(day: monday, pitches: 25, days: 1)])
        #expect(evaluate([game(monday, 15)], today: day(1)).status.maxPitches == 75)
    }

    @Test func todayPitchesReduceTodayMax() {
        let status = evaluate([game(monday, 30), game(monday, 20)], today: monday).status
        guard case .ready(let max, let pitched, _) = status else { Issue.record("not ready"); return }
        #expect(max == 25)
        #expect(pitched == 50)
    }

    @Test func reachingDailyMaxTodayMeansRest() {
        let status = evaluate([game(monday, 40), game(monday, 35)], today: monday).status
        #expect(status.restUntil == day(5))
        #expect(status.reasons == [.restDays(day: monday, pitches: 75, days: 4)])
    }

    @Test func showcaseCountsButBullpenAndPracticeDoNot() {
        let showcase = OutingRecord(day: monday, pitches: 15, type: .showcase)
        let bullpen = OutingRecord(day: monday, pitches: 60, type: .bullpen)
        let practice = OutingRecord(day: monday, pitches: 40, type: .practice)
        #expect(evaluate([bullpen, practice], today: day(1)).status.maxPitches == 75)
        // Game 10 + showcase 15 = 25 -> 1 day; the bullpen adds nothing.
        #expect(evaluate([game(monday, 10), showcase, bullpen], today: day(1)).status.restUntil == day(2))
    }

    @Test func dailyMaxReachedWithNoRestDays() {
        // A custom league rule: max 20 a day, never any rest days.
        var group = pitchSmart.ageGroup(id: "9-10")!
        group.dailyMax = 20
        group.rest = [RestRange(minPitches: 1, maxPitches: nil, days: 0)]
        let rules = pitchSmart.duplicated(id: "c", name: "C").with([group])
        let status = evaluate([game(monday, 20)], today: monday, rules: rules).status
        #expect(status.restUntil == day(1))
        #expect(status.reasons == [.dailyMaxReached(pitches: 20, max: 20)])
    }
}

@Suite("Three days in a row")
struct ConsecutiveDayTests {
    @Test func cannotPitchThirdDay() {
        let evaluation = evaluate([game(monday, 10), game(day(1), 10)], today: day(2))
        #expect(evaluation.status.restUntil == day(3))
        #expect(evaluation.status.reasons == [.consecutiveDays(count: 2, lastDay: day(1))])
        #expect(evaluation.warnings.contains(.consecutiveDays(count: 2, cannotPitchOn: day(2))))
        #expect(evaluate([game(monday, 10), game(day(1), 10)], today: day(3)).status.maxPitches == 75)
    }

    @Test func secondDayWarnsAboutTomorrow() {
        let evaluation = evaluate([game(monday, 10), game(day(1), 10)], today: day(1))
        #expect(evaluation.status.maxPitches == 65)
        #expect(evaluation.warnings == [.consecutiveDays(count: 2, cannotPitchOn: day(2))])
        #expect(evaluation.status.hints.allSatisfy { $0.canPitchAgain >= day(3) })
    }

    @Test func appliesRegardlessOfPitchCount() {
        #expect(evaluate([game(monday, 1), game(day(1), 1)], today: day(2)).status.restUntil == day(3))
    }

    @Test func bullpenDoesNotBreakOrExtendStreak() {
        let bullpen = OutingRecord(day: day(1), pitches: 30, type: .bullpen)
        #expect(evaluate([game(monday, 10), bullpen], today: day(2)).status.maxPitches == 75)
    }

    @Test func gapDayResetsStreak() {
        let evaluation = evaluate([game(monday, 10), game(day(2), 10)], today: day(3))
        #expect(evaluation.status.maxPitches == 75)
        #expect(evaluation.warnings.isEmpty)
    }

    @Test func pitchedYesterdayHintsIncludeThirdDayRule() {
        // Pitching today would be 2 in a row, so even 1-20 pitches means no pitching tomorrow.
        let hints = evaluate([game(day(-1), 10)], today: monday).status.hints
        #expect(hints.first == RestHint(totalPitchesToday: 35, morePitches: 35, canPitchAgain: day(2)))
    }

    @Test func noConsecutiveRuleInCustomSet() {
        var rules = pitchSmart.duplicated(id: "c", name: "C")
        rules.maxConsecutiveGameDays = nil
        let evaluation = evaluate([game(monday, 10), game(day(1), 10)], today: day(2), rules: rules)
        #expect(evaluation.status.maxPitches == 75)
        #expect(evaluation.warnings.isEmpty)
    }
}

@Suite("Hints")
struct HintTests {
    @Test func freshArmAges9to10() {
        let hints = evaluate([], today: monday).status.hints
        #expect(hints == [
            RestHint(totalPitchesToday: 20, morePitches: 20, canPitchAgain: day(1)),
            RestHint(totalPitchesToday: 35, morePitches: 35, canPitchAgain: day(2)),
            RestHint(totalPitchesToday: 50, morePitches: 50, canPitchAgain: day(3)),
            RestHint(totalPitchesToday: 65, morePitches: 65, canPitchAgain: day(4)),
            RestHint(totalPitchesToday: 75, morePitches: 75, canPitchAgain: day(5)),
        ])
    }

    @Test func afterPitchingTodaySkipsUsedRanges() {
        let hints = evaluate([game(monday, 25)], today: monday).status.hints
        #expect(hints.first == RestHint(totalPitchesToday: 35, morePitches: 10, canPitchAgain: day(2)))
        #expect(hints.count == 4)
    }

    @Test func ages7to8StopAtDailyMax() {
        let hints = evaluate([], today: monday, group: "7-8").status.hints
        #expect(hints.map(\.totalPitchesToday) == [20, 35, 50])
    }
}

@Suite("12-month innings")
struct InningsTests {
    // Ages 7-8: 60 innings = 180 outs; warning from 80% = 144 outs.
    @Test(arguments: [(143, nil), (144, "near"), (179, "near"), (180, "reached"), (200, "reached")] as [(Int, String?)])
    func limitWarnings(outs: Int, expected: String?) {
        let evaluation = evaluate([game(day(-30), 40, outs: outs)], today: monday, group: "7-8")
        let warning: String? = evaluation.warnings.compactMap {
            switch $0 {
            case .inningsNearLimit: "near"
            case .inningsLimitReached: "reached"
            default: nil
            }
        }.first
        #expect(warning == expected)
        #expect(evaluation.innings.outs == outs)
        #expect(evaluation.innings.limit == 60)
    }

    @Test func rolling365DayWindow() {
        let inside = game(monday.adding(days: -364), 30, outs: 9)
        let outside = game(monday.adding(days: -365), 30, outs: 300)
        let usage = evaluate([inside, outside], today: monday, group: "15-16").innings
        #expect(usage.outs == 9)
        #expect(usage.windowStart == monday.adding(days: -364))
        #expect(usage.limit == 100)
    }

    @Test func practiceInningsNotCounted() {
        let practice = OutingRecord(day: day(-3), pitches: 30, outs: 300, type: .practice)
        #expect(evaluate([practice], today: monday, group: "7-8").innings.outs == 0)
    }

    @Test func ages9to12Limit80() {
        // 80 innings = 240 outs; warning from 80% = 192 outs.
        for group in ["9-10", "11-12"] {
            #expect(evaluate([game(day(-5), 40, outs: 191)], today: monday, group: group).warnings.isEmpty)
            #expect(evaluate([game(day(-5), 40, outs: 192)], today: monday, group: group).warnings
                == [.inningsNearLimit(outs: 192, limit: 80)])
            #expect(evaluate([game(day(-5), 40, outs: 240)], today: monday, group: group).warnings
                == [.inningsLimitReached(outs: 240, limit: 80)])
        }
    }

    @Test func todoGroupsHaveNoLimitOrWarning() {
        let evaluation = evaluate([game(day(-5), 40, outs: 900)], today: monday, group: "19-22")
        #expect(evaluation.innings.limit == nil)
        #expect(evaluation.warnings.isEmpty)
    }
}

@Suite("Soreness and no-limit sets")
struct SorenessTests {
    @Test func recentSorenessWarns() {
        let evaluation = evaluate([game(day(-1), 30, soreness: 2)], today: monday)
        #expect(evaluation.warnings == [.soreness(level: 2, day: day(-1))])
    }

    @Test func laterZeroClearsIt() {
        let outings = [game(day(-5), 30, soreness: 3), game(day(-2), 10, soreness: 0)]
        #expect(evaluate(outings, today: monday).warnings.isEmpty)
    }

    @Test func missingRatingDoesNotClearIt() {
        let outings = [game(day(-5), 30, soreness: 1), game(day(-2), 10)]
        #expect(evaluate(outings, today: monday).warnings == [.soreness(level: 1, day: day(-5))])
    }

    @Test func fourteenDayWindow() {
        #expect(!evaluate([game(day(-13), 10, soreness: 1)], today: monday).warnings.isEmpty)
        #expect(evaluate([game(day(-14), 10, soreness: 1)], today: monday).warnings.isEmpty)
    }

    @Test func softballHasNoLimitsButStillWarns() throws {
        let softball = try BuiltInRules.softballDefault()
        let evaluation = evaluate([game(day(-1), 120, soreness: 1)], today: monday, group: nil, rules: softball)
        #expect(evaluation.status == .noLimits(.ruleSetHasNoLimits))
        #expect(evaluation.warnings == [.soreness(level: 1, day: day(-1))])
    }

    @Test func ageOutsideRules() {
        #expect(evaluate([], today: monday, group: nil).status == .noLimits(.ageOutsideRules))
    }
}
