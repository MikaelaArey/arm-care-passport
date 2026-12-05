import Foundation
import PitchRules

enum History {
    /// Cells for a month grid: leading nils so day 1 lands under its weekday column.
    /// `firstWeekday` follows Calendar (1 = Sunday, 2 = Monday, ...).
    static func calendarCells(for month: MonthStamp, firstWeekday: Int) -> [DayStamp?] {
        let leading = (month.firstDay.weekday - firstWeekday + 7) % 7
        let days = (0..<month.numberOfDays).map { Optional(month.firstDay.adding(days: $0)) }
        return Array(repeating: nil, count: leading) + days
    }

    struct DayTotal: Equatable {
        var pitches = 0
        /// True when any outing that day counts toward the rules (game, showcase).
        var counted = false
    }

    static func dayTotals(_ outings: [Outing], ruleSet: RuleSet) -> [DayStamp: DayTotal] {
        outings.reduce(into: [:]) { totals, outing in
            totals[outing.day, default: DayTotal()].pitches += outing.pitches
            if ruleSet.counts(outing.type) { totals[outing.day]!.counted = true }
        }
    }

    struct TeamTotal: Equatable, Identifiable {
        var team: String
        var totals: OutingTotals
        var id: String { team }
    }

    static let noTeamName = "No team"

    /// Totals per team, most pitches first. Names are grouped ignoring case and spaces;
    /// the spelling used most often is shown (ties go to the newest outing's spelling).
    static func teamTotals(_ outings: [Outing]) -> [TeamTotal] {
        let groups = Dictionary(grouping: outings) {
            $0.teamName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        return groups.map { key, outings in
            TeamTotal(team: key.isEmpty ? noTeamName : displayName(outings), totals: OutingTotals(outings))
        }
        .sorted { ($0.totals.pitches, $1.team) > ($1.totals.pitches, $0.team) }
    }

    private static func displayName(_ outings: [Outing]) -> String {
        let spellings = Dictionary(grouping: outings) { $0.teamName.trimmingCharacters(in: .whitespacesAndNewlines) }
        return spellings.max { a, b in
            let newestA = a.value.map(\.dayKey).max()!, newestB = b.value.map(\.dayKey).max()!
            return (a.value.count, newestA) < (b.value.count, newestB)
        }!.key
    }

    /// Years with outings plus the current year, newest first.
    static func seasons(_ outings: [Outing], currentYear: Int) -> [Int] {
        Set(outings.map(\.day.year) + [currentYear]).sorted(by: >)
    }

    static func sortedNewestFirst(_ outings: [Outing]) -> [Outing] {
        outings.sorted { ($0.dayKey, $0.createdAt) > ($1.dayKey, $1.createdAt) }
    }
}
