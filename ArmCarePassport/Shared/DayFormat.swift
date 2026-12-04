import Foundation
import PitchRules

enum DayFormat {
    /// "Tue, Dec 8"
    static func weekdayDate(_ day: DayStamp) -> String {
        day.date().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Sat"
    static func weekday(_ day: DayStamp) -> String {
        day.date().formatted(.dateTime.weekday(.abbreviated))
    }

    /// "today", "tomorrow", "yesterday", otherwise "Tue, Dec 8".
    static func relative(_ day: DayStamp, today: DayStamp = .today()) -> String {
        switch today.days(until: day) {
        case 0: "today"
        case 1: "tomorrow"
        case -1: "yesterday"
        default: weekdayDate(day)
        }
    }

    /// For the middle of a sentence: "today", "yesterday", "on Tue, Dec 8".
    static func inSentence(_ day: DayStamp, today: DayStamp = .today()) -> String {
        abs(today.days(until: day)) <= 1 ? relative(day, today: today) : "on \(weekdayDate(day))"
    }
}
