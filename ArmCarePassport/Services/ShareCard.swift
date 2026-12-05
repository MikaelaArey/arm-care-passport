import Foundation
import PitchRules

/// What goes on the shareable status card. First name only: no photo, birth date or
/// last name. Soreness is left out because it's health information.
struct ShareCard: Equatable {
    var name: String
    var tone: StatusTone
    var label: String
    var headline: String
    var details: [String]
    var warnings: [String]
    var lastOuting: String?
    var asOf: String
    var ruleSetName: String

    /// Plain-text version for messages, e.g.
    /// "Ava – Ready, up to 75 pitches today (within Pitch Smart guidelines). Last outing: 52 pitches on Sat, Dec 5."
    var text: String {
        var sentence = "\(name) – "
        sentence += tone == .ready ? "Ready, \(headline.lowercasedFirst)" : headline
        if tone != .neutral, let reason = details.first { sentence += " (\(reason.lowercasedFirst))" }
        sentence += "."
        var parts = [sentence]
        parts += warnings.map { "\($0)." }
        if let lastOuting { parts.append("Last outing: \(lastOuting).") }
        parts.append("Logged by family in Arm Care Passport, \(asOf).")
        return parts.joined(separator: " ")
    }

    static func make(status: PlayerStatus, lastOuting: Outing?) -> ShareCard {
        let summary = StatusText.summary(status, includeSoreness: false)
        var details = summary.details.filter { $0 != "Can pitch again that day." }
        if summary.tone == .ready {
            // Lead with the guidelines line; "Already threw" follows it.
            details = details.filter { $0.hasPrefix("Within") } + details.filter { !$0.hasPrefix("Within") }
        }
        return ShareCard(
            name: status.name,
            tone: summary.tone,
            label: summary.label,
            headline: summary.headline,
            details: details,
            warnings: summary.warnings,
            lastOuting: lastOuting.map { outingText($0, today: status.today) },
            asOf: DayFormat.weekdayDate(status.today),
            ruleSetName: status.ruleSet.name)
    }

    /// "52 pitches on Sat, Dec 5 (Game, Thunder 10U)"
    static func outingText(_ outing: Outing, today: DayStamp) -> String {
        let when = DayFormat.inSentence(outing.day, today: today)
        var context = [outing.type.shortName]
        if !outing.teamName.isEmpty { context.append(outing.teamName) }
        return "\(outing.pitches) pitches \(when) (\(context.joined(separator: ", ")))"
    }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

extension Player {
    var lastOuting: Outing? {
        outings.max { ($0.dayKey, $0.createdAt) < ($1.dayKey, $1.createdAt) }
    }
}
