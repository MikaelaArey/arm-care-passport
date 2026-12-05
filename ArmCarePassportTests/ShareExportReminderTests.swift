import Foundation
import SwiftData
import Testing
import PitchRules
@testable import ArmCarePassport

/// Saturday, Dec 5, 2026.
private let saturday = DayStamp(year: 2026, month: 12, day: 5)

@MainActor
struct ShareExportReminderTests {
    let container: ModelContainer

    init() throws {
        container = try ModelContainer(for: Player.self, Outing.self, CustomRuleSet.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    /// Ava turns 10 in 2026, so she's in Pitch Smart's 9-10 group (max 75).
    private func makePlayer(_ name: String = "Ava Martinez", sport: Sport = .baseball) -> Player {
        let player = Player(name: name, birthDay: DayStamp(year: 2016, month: 3, day: 1), sport: sport)
        container.mainContext.insert(player)
        return player
    }

    @discardableResult
    private func log(_ player: Player, _ offset: Int, _ pitches: Int, team: String = "Thunder 10U",
                     type: OutingType = .game, soreness: Int? = nil, note: String = "") -> Outing {
        let outing = Outing(day: saturday.adding(days: offset), teamName: team, pitches: pitches, outs: 9,
                            type: type, note: note, soreness: soreness)
        container.mainContext.insert(outing)
        outing.player = player
        return outing
    }

    private func card(_ player: Player) -> ShareCard {
        ShareCard.make(status: PlayerStatus(player: player, customSets: [], today: saturday), lastOuting: player.lastOuting)
    }

    // MARK: - Share card

    @Test func readyCardText() {
        let ava = makePlayer()
        log(ava, -5, 52)
        let c = card(ava)
        #expect(c.name == "Ava")
        #expect(c.text == "Ava – Ready, up to 75 pitches today (within Pitch Smart guidelines). Last outing: 52 pitches on Mon, Nov 30 (Game, Thunder 10U). Logged by family in Arm Care Passport, Sat, Dec 5.")
    }

    @Test func restCardText() {
        let ava = makePlayer()
        log(ava, -1, 52)
        let c = card(ava)
        #expect(c.tone == .rest)
        #expect(c.details == ["52 pitches yesterday needs 3 days rest"])
        #expect(c.text.hasPrefix("Ava – Rest until Tue, Dec 8 (52 pitches yesterday needs 3 days rest). Last outing: 52 pitches yesterday (Game, Thunder 10U)."))
    }

    @Test func cardLeavesOutSorenessAndPrivateDetails() {
        let ava = makePlayer()
        log(ava, -1, 10, soreness: 3)
        let c = card(ava)
        #expect(!c.text.localizedCaseInsensitiveContains("sore"))
        #expect(!c.text.contains("Martinez"))
        #expect(!c.text.contains("2016"))
        #expect(!c.text.localizedCaseInsensitiveContains("safe"))
    }

    @Test func cardKeepsDaysInARowWarning() {
        let ava = makePlayer()
        log(ava, -1, 10)
        log(ava, 0, 10)
        #expect(card(ava).warnings == ["Pitched 2 days in a row: can't pitch tomorrow"])
    }

    @Test func softballCardHasNoParentTip() {
        let mia = makePlayer("Mia", sport: .softball)
        let c = card(mia)
        #expect(c.text == "Mia – No official limits. Logged by family in Arm Care Passport, Sat, Dec 5.")
    }

    // MARK: - CSV

    @Test func escaping() {
        #expect(CSVExporter.escape("Thunder") == "Thunder")
        #expect(CSVExporter.escape("Smith, Jr.") == "\"Smith, Jr.\"")
        #expect(CSVExporter.escape("He said \"ow\"") == "\"He said \"\"ow\"\"\"")
        #expect(CSVExporter.escape("line1\nline2") == "\"line1\nline2\"")
        // Formula injection is defused.
        #expect(CSVExporter.escape("=HYPERLINK(\"x\")") == "\"'=HYPERLINK(\"\"x\"\")\"")
        #expect(CSVExporter.escape("+1") == "'+1")
        #expect(CSVExporter.escape("@team") == "'@team")
    }

    @Test func csvSortsByPlayerThenDate() {
        let ava = makePlayer("Ava")
        let leo = makePlayer("leo")
        log(leo, -1, 20, team: "School")
        log(ava, -2, 45, note: "Felt good, threw strikes")
        log(ava, -9, 30, type: .bullpen, soreness: 1)
        let lines = CSVExporter.csv(players: [leo, ava]).components(separatedBy: "\r\n")
        #expect(lines[0] == "Player,Sport,Date,Team or event,Type,Pitches,Innings,Arm soreness (0-3),Note")
        #expect(lines[1] == "Ava,Baseball,2026-11-26,Thunder 10U,Bullpen,30,3,1,")
        #expect(lines[2] == "Ava,Baseball,2026-12-03,Thunder 10U,Game,45,3,,\"Felt good, threw strikes\"")
        #expect(lines[3] == "leo,Baseball,2026-12-04,School,Game,20,3,,")
        #expect(lines.last == "")
        #expect(CSVExporter.filename(today: saturday) == "arm-care-passport-2026-12-05.csv")
    }

    // MARK: - Reminders

    @Test func restRemindersOnlyForRestingPlayers() {
        let ava = makePlayer("Ava")
        let leo = makePlayer("Leo")
        log(ava, -1, 52)          // 3 days rest -> Tue, Dec 8
        log(leo, -6, 52)          // rest already over
        let reminders = Reminders.restReminders(players: [ava, leo], customSets: [], today: saturday)
        #expect(reminders.count == 1)
        let reminder = reminders[0]
        #expect(reminder.day == DayStamp(year: 2026, month: 12, day: 8))
        #expect(reminder.title == "Ava can pitch again today")
        #expect(reminder.body == "Up to 75 pitches, within Pitch Smart guidelines. Log every outing to keep this accurate.")
    }

    @Test func noRestRemindersForSoftballDefault() {
        let mia = makePlayer("Mia", sport: .softball)
        log(mia, -1, 110)
        #expect(Reminders.restReminders(players: [mia], customSets: [], today: saturday).isEmpty)
    }
}
