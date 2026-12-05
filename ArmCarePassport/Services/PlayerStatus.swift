import Foundation
import PitchRules

/// Everything the status card needs for one player on one day.
struct PlayerStatus {
    let name: String
    let age: Int
    let ruleSet: RuleSet
    let ageGroup: AgeGroupRule?
    let evaluation: Evaluation
    let today: DayStamp

    init(name: String, age: Int, records: [OutingRecord], ruleSet: RuleSet,
         ageGroup: AgeGroupRule?, today: DayStamp) {
        self.name = name
        self.age = age
        self.ruleSet = ruleSet
        self.ageGroup = ageGroup
        self.today = today
        self.evaluation = PitchingEngine.evaluate(outings: records, today: today,
                                                  ruleSet: ruleSet, ageGroup: ageGroup)
    }

    init(player: Player, customSets: [CustomRuleSet], today: DayStamp) {
        let ruleSet = RuleSets.resolve(for: player, custom: customSets)
        self.init(name: player.firstName, age: player.age(on: today), records: player.records,
                  ruleSet: ruleSet, ageGroup: player.ageGroup(in: ruleSet, on: today), today: today)
    }

    var summary: StatusSummary { StatusText.summary(self) }
}

enum StatusTone: Equatable {
    case ready, rest, neutral
}

struct StatusSummary: Equatable {
    var tone: StatusTone
    /// Short label always shown next to the color: "Ready", "Rest", "No limits".
    var label: String
    var headline: String
    var details: [String]
    /// Soreness 2-3: shown above the status, never changes it.
    var checkArm: String?
    var warnings: [String]
    var hints: [String]

    /// One sentence for VoiceOver.
    func spoken(name: String) -> String {
        ([name, label, headline] + [checkArm].compactMap { $0 } + details + warnings)
            .joined(separator: ". ")
    }
}

/// All status wording. Never call a status "safe"; say "within Pitch Smart guidelines".
enum StatusText {
    /// `includeSoreness: false` leaves soreness out (used for share cards).
    static func summary(_ status: PlayerStatus, includeSoreness: Bool = true) -> StatusSummary {
        let today = status.today
        var summary: StatusSummary

        switch status.evaluation.status {
        case .ready(let max, let pitchedToday, let hints):
            var details = ["Within \(guidelinesName(status.ruleSet)) guidelines"]
            if pitchedToday > 0 { details.insert("Already threw \(pitchedToday) today", at: 0) }
            summary = StatusSummary(
                tone: .ready, label: "Ready",
                headline: "Up to \(max) pitches today",
                details: details, warnings: [],
                hints: hints.map { hint($0, pitchedToday: pitchedToday, today: today) })

        case .rest(let until, let reasons):
            summary = StatusSummary(
                tone: .rest, label: "Rest",
                headline: "Rest until \(DayFormat.weekdayDate(until))",
                details: reasons.map { reason($0, today: today) } + ["Can pitch again that day."],
                warnings: [], hints: [])

        case .noLimits(let why):
            let headline = switch why {
            case .ruleSetHasNoLimits: "No official limits"
            case .ageOutsideRules: "No \(guidelinesName(status.ruleSet)) limits for age \(status.age)"
            }
            let detail = switch why {
            case .ruleSetHasNoLimits: "Set your own with a custom rule set."
            case .ageOutsideRules: "Follow your league's rules."
            }
            summary = StatusSummary(tone: .neutral, label: "No limits", headline: headline,
                                    details: [detail], warnings: [], hints: [])
        }

        for warning in status.evaluation.warnings {
            switch warning {
            case .consecutiveDays(let count, let cannotPitchOn):
                // When today is the blocked day, the rest status already says so.
                guard cannotPitchOn > today else { continue }
                summary.warnings.append("Pitched \(count) days in a row: can't pitch \(DayFormat.relative(cannotPitchOn, today: today))")
            case .inningsNearLimit(let outs, let limit):
                summary.warnings.append("\(Innings.notation(outs: outs)) of \(limit) innings used in the last 12 months")
            case .inningsLimitReached(_, let limit):
                summary.warnings.append("Reached the \(limit)-inning limit for the last 12 months")
            case .soreness(let level, let day):
                guard includeSoreness else { continue }
                let when = DayFormat.inSentence(day, today: today)
                if level >= 2 {
                    summary.checkArm = "Soreness \(level) logged \(when). Any arm pain means stop throwing and see a doctor."
                } else {
                    summary.warnings.append("Soreness \(level) (a little tight) logged \(when)")
                }
            }
        }
        return summary
    }

    static func reason(_ reason: RestReason, today: DayStamp) -> String {
        switch reason {
        case .restDays(let day, let pitches, let days):
            "\(pitches) pitches \(DayFormat.inSentence(day, today: today)) needs \(days) \(days == 1 ? "day" : "days") rest"
        case .consecutiveDays(let count, _):
            "Pitched in games \(count) days in a row"
        case .dailyMaxReached(_, let max):
            "Reached the daily max of \(max) today"
        }
    }

    static func hint(_ hint: RestHint, pitchedToday: Int, today: DayStamp) -> String {
        let when = DayFormat.relative(hint.canPitchAgain, today: today)
        let amount = pitchedToday == 0 ? "Up to \(hint.totalPitchesToday)" : "Up to \(hint.morePitches) more"
        return "\(amount): can pitch again \(when)"
    }

    /// "Pitch Smart" for the built-in set; a custom set's own name otherwise.
    static func guidelinesName(_ ruleSet: RuleSet) -> String {
        ruleSet.id == RuleSets.pitchSmart.id ? "Pitch Smart" : ruleSet.name
    }
}

/// Totals for a set of outings (season, team, ...).
struct OutingTotals: Equatable {
    var outings = 0
    var pitches = 0
    var outs = 0

    init(_ outings: [Outing]) {
        self.outings = outings.count
        self.pitches = outings.reduce(0) { $0 + $1.pitches }
        self.outs = outings.reduce(0) { $0 + $1.outs }
    }

    var inningsText: String { Innings.notation(outs: outs) }
}
