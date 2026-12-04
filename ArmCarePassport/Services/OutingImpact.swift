import Foundation
import PitchRules

/// What logging an outing means for the player, shown live in the Log Outing sheet.
enum OutingImpact: Equatable {
    /// Bullpens and practices don't count toward Pitch Smart rest.
    case notCounted(OutingType)
    /// The rule set has no limits, or the player's age is outside it.
    case noLimits
    /// Earliest day they can pitch in a game again. `dailyMax` is set when the day's
    /// total (this outing plus others that day) goes over the daily max.
    case canPitchAgain(DayStamp, restDays: Int, dailyMax: Int?)

    /// `existing` must not include the outing being edited.
    static func of(_ outing: OutingRecord, existing: [OutingRecord],
                   ruleSet: RuleSet, ageGroup: AgeGroupRule?) -> OutingImpact {
        guard ruleSet.hasLimits, let group = ageGroup else { return .noLimits }
        guard ruleSet.counts(outing.type), outing.pitches > 0 else { return .notCounted(outing.type) }

        // Only history up to the outing's day matters for when they can pitch next.
        let history = existing.filter { $0.day <= outing.day } + [outing]
        let dayTotal = history
            .filter { $0.day == outing.day && ruleSet.counts($0.type) }
            .reduce(0) { $0 + $1.pitches }
        let nextDay = outing.day.adding(days: 1)
        let evaluation = PitchingEngine.evaluate(outings: history, today: nextDay, ruleSet: ruleSet, ageGroup: group)

        let eligible: DayStamp
        switch evaluation.status {
        case .ready: eligible = nextDay
        case .rest(let until, _): eligible = until
        case .noLimits: return .noLimits
        }
        return .canPitchAgain(eligible,
                              restDays: outing.day.days(until: eligible) - 1,
                              dailyMax: dayTotal > group.dailyMax ? group.dailyMax : nil)
    }
}

enum RecentTeams {
    /// Team names for quick re-pick, newest first: this player's teams, then other players'.
    /// Case-insensitive duplicates are dropped.
    static func names(from outings: [Outing], player: Player?, limit: Int = 6) -> [String] {
        let sorted = outings.sorted { $0.createdAt > $1.createdAt }
        let mine = sorted.filter { $0.player?.id == player?.id }
        let others = sorted.filter { $0.player?.id != player?.id }

        var seen = Set<String>()
        var names: [String] = []
        for outing in mine + others {
            let name = outing.teamName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, seen.insert(name.lowercased()).inserted else { continue }
            names.append(name)
            if names.count == limit { break }
        }
        return names
    }
}
