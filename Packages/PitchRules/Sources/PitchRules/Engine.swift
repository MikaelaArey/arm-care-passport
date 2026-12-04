import Foundation

public struct OutingRecord: Equatable, Sendable {
    public var day: DayStamp
    public var pitches: Int
    public var outs: Int
    public var type: OutingType
    /// 0-3, nil when not recorded.
    public var soreness: Int?

    public init(day: DayStamp, pitches: Int, outs: Int = 0, type: OutingType = .game, soreness: Int? = nil) {
        self.day = day
        self.pitches = pitches
        self.outs = outs
        self.type = type
        self.soreness = soreness
    }
}

public enum RestReason: Equatable, Sendable {
    /// `pitches` thrown on `day` require `days` full days of rest.
    case restDays(day: DayStamp, pitches: Int, days: Int)
    /// Pitched `count` days in a row ending on `lastDay`.
    case consecutiveDays(count: Int, lastDay: DayStamp)
    /// Reached the daily max today (only used when no rest days apply).
    case dailyMaxReached(pitches: Int, max: Int)
}

/// "Stay at or under `totalPitchesToday` and they can pitch again on `canPitchAgain`."
public struct RestHint: Equatable, Sendable {
    public let totalPitchesToday: Int
    public let morePitches: Int
    public let canPitchAgain: DayStamp
}

public enum NoLimitsReason: Equatable, Sendable {
    case ruleSetHasNoLimits
    case ageOutsideRules
}

public enum PitchStatus: Equatable, Sendable {
    case ready(maxPitches: Int, pitchedToday: Int, hints: [RestHint])
    case rest(until: DayStamp, reasons: [RestReason])
    case noLimits(NoLimitsReason)
}

public enum PitchWarning: Equatable, Sendable {
    case consecutiveDays(count: Int, cannotPitchOn: DayStamp)
    case inningsNearLimit(outs: Int, limit: Int)
    case inningsLimitReached(outs: Int, limit: Int)
    case soreness(level: Int, day: DayStamp)
}

public struct InningsUsage: Equatable, Sendable {
    public let outs: Int
    /// Innings allowed in 12 months; nil when the rule set has none for this age.
    public let limit: Int?
    public let windowStart: DayStamp
}

public struct Evaluation: Equatable, Sendable {
    public let status: PitchStatus
    public let warnings: [PitchWarning]
    public let innings: InningsUsage
}

public enum PitchingEngine {
    /// Warn once innings reach this share of the 12-month limit.
    public static let inningsWarningFraction = 0.8
    /// Soreness older than this many days no longer shows a warning.
    public static let sorenessLookbackDays = 14

    public static func evaluate(outings: [OutingRecord], today: DayStamp,
                                ruleSet: RuleSet, ageGroup: AgeGroupRule?) -> Evaluation {
        let counted = outings.filter { ruleSet.counts($0.type) && $0.day <= today }
        let innings = inningsUsage(counted, today: today, ruleSet: ruleSet, ageGroup: ageGroup)
        var warnings: [PitchWarning] = []

        guard ruleSet.hasLimits, let group = ageGroup else {
            warnings += sorenessWarning(outings, today: today)
            let reason: NoLimitsReason = ruleSet.hasLimits ? .ageOutsideRules : .ruleSetHasNoLimits
            return Evaluation(status: .noLimits(reason), warnings: warnings, innings: innings)
        }

        let rules = Rules(group: group, maxConsecutive: ruleSet.maxConsecutiveGameDays)
        let totals = dailyTotals(counted)
        let status = status(totals: totals, today: today, rules: rules)

        warnings += consecutiveWarning(totals: totals, today: today, maxConsecutive: rules.maxConsecutive)
        warnings += inningsWarning(innings)
        warnings += sorenessWarning(outings, today: today)
        return Evaluation(status: status, warnings: warnings, innings: innings)
    }

    // MARK: - Status

    private struct Rules {
        let group: AgeGroupRule
        let maxConsecutive: Int?
    }

    /// Pitches per day, with same-day outings added together. Days with 0 pitches are dropped.
    static func dailyTotals(_ outings: [OutingRecord]) -> [DayStamp: Int] {
        outings.reduce(into: [:]) { totals, outing in
            guard outing.pitches > 0 else { return }
            totals[outing.day, default: 0] += outing.pitches
        }
    }

    private static func status(totals: [DayStamp: Int], today: DayStamp, rules: Rules) -> PitchStatus {
        let pitchedToday = totals[today] ?? 0
        let remaining = rules.group.dailyMax - pitchedToday
        if remaining > 0, blockingReasons(on: today, totals: totals, rules: rules).isEmpty {
            let hints = restHints(totals: totals, today: today, pitchedToday: pitchedToday, rules: rules)
            return .ready(maxPitches: remaining, pitchedToday: pitchedToday, hints: hints)
        }
        let until = nextEligibleDay(from: today.adding(days: 1), totals: totals, rules: rules)
        var reasons = blockingReasons(on: until.adding(days: -1), totals: totals, rules: rules)
        if reasons.isEmpty {
            reasons = [.dailyMaxReached(pitches: pitchedToday, max: rules.group.dailyMax)]
        }
        return .rest(until: until, reasons: reasons)
    }

    /// Why the player can't pitch on `day`, looking only at days before it. Empty = eligible.
    /// "N days rest" means N full days off: eligible again on outing day + N + 1.
    private static func blockingReasons(on day: DayStamp, totals: [DayStamp: Int], rules: Rules) -> [RestReason] {
        var reasons: [RestReason] = totals
            .filter { $0.key < day }
            .compactMap { pitchedDay, pitches in
                let days = rules.group.restDays(forPitches: pitches)
                guard day < pitchedDay.adding(days: days + 1) else { return nil }
                return .restDays(day: pitchedDay, pitches: pitches, days: days)
            }
            .sorted { lhs, rhs in
                guard case .restDays(let a, _, _) = lhs, case .restDays(let b, _, _) = rhs else { return false }
                return a > b
            }
        if let max = rules.maxConsecutive {
            let streak = streakLength(endingOn: day.adding(days: -1), totals: totals)
            if streak >= max {
                reasons.append(.consecutiveDays(count: streak, lastDay: day.adding(days: -1)))
            }
        }
        return reasons
    }

    private static func nextEligibleDay(from start: DayStamp, totals: [DayStamp: Int], rules: Rules) -> DayStamp {
        var day = start
        // Rest is at most a handful of days; the cap only guards against a bad custom rule set.
        for _ in 0..<366 where !blockingReasons(on: day, totals: totals, rules: rules).isEmpty {
            day = day.adding(days: 1)
        }
        return day
    }

    private static func restHints(totals: [DayStamp: Int], today: DayStamp, pitchedToday: Int,
                                  rules: Rules) -> [RestHint] {
        var hints: [RestHint] = []
        for range in rules.group.rest where range.minPitches <= rules.group.dailyMax {
            let cap = min(range.maxPitches ?? rules.group.dailyMax, rules.group.dailyMax)
            guard cap > pitchedToday else { continue }
            var hypothetical = totals
            hypothetical[today] = cap
            let next = nextEligibleDay(from: today.adding(days: 1), totals: hypothetical, rules: rules)
            let hint = RestHint(totalPitchesToday: cap, morePitches: cap - pitchedToday, canPitchAgain: next)
            // Ranges that lead to the same day (e.g. because of the days-in-a-row rule) collapse into one.
            if hints.last?.canPitchAgain == next {
                hints[hints.count - 1] = hint
            } else {
                hints.append(hint)
            }
        }
        return hints
    }

    private static func streakLength(endingOn day: DayStamp, totals: [DayStamp: Int]) -> Int {
        var count = 0
        var cursor = day
        while totals[cursor] != nil {
            count += 1
            cursor = cursor.adding(days: -1)
        }
        return count
    }

    // MARK: - Warnings

    private static func consecutiveWarning(totals: [DayStamp: Int], today: DayStamp,
                                           maxConsecutive: Int?) -> [PitchWarning] {
        guard let max = maxConsecutive else { return [] }
        let lastDay = totals[today] != nil ? today : today.adding(days: -1)
        let streak = streakLength(endingOn: lastDay, totals: totals)
        guard streak >= max else { return [] }
        return [.consecutiveDays(count: streak, cannotPitchOn: lastDay.adding(days: 1))]
    }

    private static func inningsUsage(_ counted: [OutingRecord], today: DayStamp,
                                     ruleSet: RuleSet, ageGroup: AgeGroupRule?) -> InningsUsage {
        let windowStart = today.adding(days: -364)
        let outs = counted.filter { $0.day >= windowStart }.reduce(0) { $0 + $1.outs }
        let limit = ruleSet.hasLimits ? ageGroup?.inningsPer12Months : nil
        return InningsUsage(outs: outs, limit: limit, windowStart: windowStart)
    }

    private static func inningsWarning(_ usage: InningsUsage) -> [PitchWarning] {
        guard let limit = usage.limit, limit > 0 else { return [] }
        let limitOuts = limit * 3
        if usage.outs >= limitOuts {
            return [.inningsLimitReached(outs: usage.outs, limit: limit)]
        }
        if Double(usage.outs) >= Double(limitOuts) * inningsWarningFraction {
            return [.inningsNearLimit(outs: usage.outs, limit: limit)]
        }
        return []
    }

    /// Soreness from the most recent outing that recorded it, if within the lookback window.
    /// A later rating of 0 clears an earlier sore rating.
    private static func sorenessWarning(_ outings: [OutingRecord], today: DayStamp) -> [PitchWarning] {
        let cutoff = today.adding(days: -(sorenessLookbackDays - 1))
        let latest = outings
            .filter { $0.soreness != nil && $0.day <= today && $0.day >= cutoff }
            .max { ($0.day, $0.soreness!) < ($1.day, $1.soreness!) }
        guard let latest, let level = latest.soreness, level > 0 else { return [] }
        return [.soreness(level: level, day: latest.day)]
    }
}

// MARK: - Months off

public struct MonthActivity: Equatable, Sendable {
    public let month: MonthStamp
    public let threw: Bool
}

public struct MonthsOffSummary: Equatable, Sendable {
    /// Pitch Smart: at least 4 months off a year, with 2-3 of them in a row.
    public static let goalMonthsOff = 4
    public static let goalRunInARow = 2

    /// The last 12 full months, oldest first.
    public let months: [MonthActivity]
    public let monthsOff: Int
    public let longestRunOff: Int

    public var meetsGoal: Bool {
        monthsOff >= Self.goalMonthsOff && longestRunOff >= Self.goalRunInARow
    }
}

public enum MonthsOff {
    /// Based only on logged outings of any type: a month with nothing logged counts as off.
    public static func summary(activeDays: [DayStamp], today: DayStamp) -> MonthsOffSummary {
        let thrown = Set(activeDays.map(MonthStamp.init))
        let current = MonthStamp(today)
        let months = (1...12).reversed().map { offset in
            let month = current.adding(months: -offset)
            return MonthActivity(month: month, threw: thrown.contains(month))
        }
        var longest = 0
        var run = 0
        for month in months {
            run = month.threw ? 0 : run + 1
            longest = max(longest, run)
        }
        return MonthsOffSummary(months: months, monthsOff: months.filter { !$0.threw }.count, longestRunOff: longest)
    }
}
