import Foundation
import SwiftData
import PitchRules

@Model
final class Outing {
    var id: UUID = UUID()
    /// "yyyy-MM-dd": an outing belongs to a calendar day, not a moment in time.
    var dayKey: String = ""
    var teamName: String = ""
    var pitches: Int = 0
    /// Innings stored as outs so 4⅔ innings is exactly 14.
    var outs: Int = 0
    var typeRaw: String = OutingType.game.rawValue
    var note: String = ""
    /// 0-3, nil when the parent skipped it.
    var soreness: Int?
    var createdAt: Date = Date()
    var player: Player?

    init(day: DayStamp, teamName: String, pitches: Int, outs: Int, type: OutingType,
         note: String = "", soreness: Int? = nil) {
        self.dayKey = day.key
        self.teamName = teamName
        self.pitches = pitches
        self.outs = outs
        self.typeRaw = type.rawValue
        self.note = note
        self.soreness = soreness
    }

    var day: DayStamp {
        get { DayStamp(dayKey) ?? DayStamp(createdAt) }
        set { dayKey = newValue.key }
    }

    var type: OutingType {
        get { OutingType(rawValue: typeRaw) ?? .game }
        set { typeRaw = newValue.rawValue }
    }

    var inningsText: String {
        Innings.notation(outs: outs)
    }

    var record: OutingRecord {
        OutingRecord(day: day, pitches: pitches, outs: outs, type: type, soreness: soreness)
    }
}
