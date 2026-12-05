import Foundation
import CoreTransferable
import UniformTypeIdentifiers
import PitchRules

enum CSVExporter {
    static let header = ["Player", "Sport", "Date", "Team or event", "Type", "Pitches", "Innings",
                         "Arm soreness (0-3)", "Note"]

    /// Every outing for every player, sorted by player then date. RFC 4180 (CRLF, quoted fields).
    static func csv(players: [Player]) -> String {
        var lines = [row(header)]
        for player in players.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) {
            let outings = player.outings.sorted { ($0.dayKey, $0.createdAt) < ($1.dayKey, $1.createdAt) }
            for outing in outings {
                lines.append(row([
                    player.name,
                    player.sport.displayName,
                    outing.dayKey,
                    outing.teamName,
                    outing.type.displayName,
                    "\(outing.pitches)",
                    outing.inningsText,
                    outing.soreness.map(String.init) ?? "",
                    outing.note,
                ]))
            }
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    static func row(_ fields: [String]) -> String {
        fields.map(escape).joined(separator: ",")
    }

    /// Quotes fields that need it, and defuses text a spreadsheet would run as a formula.
    static func escape(_ field: String) -> String {
        var value = field
        if let first = value.first, "=+-@\t\r".contains(first) {
            value = "'" + value
        }
        guard value.contains(where: { ",\"\n\r".contains($0) }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func filename(today: DayStamp = .today()) -> String {
        "arm-care-passport-\(today.key).csv"
    }
}

/// A CSV file that's written only when the share sheet asks for it.
struct CSVFile: Transferable {
    let text: String
    let filename: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appending(path: file.filename)
            // The byte-order mark makes Excel read names with accents correctly.
            try Data(("\u{FEFF}" + file.text).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
