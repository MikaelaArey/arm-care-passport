import Foundation
import Testing
@testable import PitchRules

@Suite("DayStamp")
struct DayStampTests {
    @Test func parsesAndFormats() {
        #expect(DayStamp("2026-12-01") == DayStamp(year: 2026, month: 12, day: 1))
        #expect(DayStamp(year: 2026, month: 3, day: 7).key == "2026-03-07")
    }

    @Test(arguments: ["2026-02-30", "2026-13-01", "2026-12", "abc", ""])
    func rejectsBadKeys(_ key: String) {
        #expect(DayStamp(key) == nil)
    }

    @Test func addsAcrossMonthsYearsAndLeapDays() {
        #expect(DayStamp(year: 2026, month: 12, day: 31).adding(days: 1) == DayStamp(year: 2027, month: 1, day: 1))
        #expect(DayStamp(year: 2028, month: 2, day: 28).adding(days: 1) == DayStamp(year: 2028, month: 2, day: 29))
        #expect(DayStamp(year: 2026, month: 3, day: 1).adding(days: -1) == DayStamp(year: 2026, month: 2, day: 28))
        #expect(DayStamp(year: 2026, month: 1, day: 1).days(until: DayStamp(year: 2027, month: 1, day: 1)) == 365)
    }

    @Test func ignoresDaylightSavingAndTimeZone() {
        // US clocks change on Mar 8, 2026; days must still be exactly one apart.
        #expect(DayStamp(year: 2026, month: 3, day: 8).adding(days: 1) == DayStamp(year: 2026, month: 3, day: 9))
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let stamp = DayStamp(year: 2026, month: 7, day: 4)
        #expect(DayStamp(stamp.date(in: tokyo), calendar: tokyo) == stamp)
    }

    @Test func weekdayAndMonthLength() {
        #expect(DayStamp(year: 2026, month: 12, day: 3).weekday == 5) // Thursday
        #expect(DayStamp(year: 2026, month: 3, day: 1).weekday == 1)  // Sunday
        #expect(MonthStamp(year: 2028, month: 2).numberOfDays == 29)
        #expect(MonthStamp(year: 2026, month: 2).numberOfDays == 28)
        #expect(MonthStamp(year: 2026, month: 12).numberOfDays == 31)
        #expect(MonthStamp(year: 2026, month: 12).contains(DayStamp(year: 2026, month: 12, day: 31)))
        #expect(!MonthStamp(year: 2026, month: 12).contains(DayStamp(year: 2027, month: 12, day: 1)))
    }

    @Test func codableAsString() throws {
        let data = try JSONEncoder().encode([DayStamp(year: 2026, month: 5, day: 4)])
        #expect(String(decoding: data, as: UTF8.self) == "[\"2026-05-04\"]")
        #expect(try JSONDecoder().decode([DayStamp].self, from: data) == [DayStamp(year: 2026, month: 5, day: 4)])
    }
}

@Suite("Innings notation")
struct InningsNotationTests {
    @Test(arguments: [("4", 12), ("4.0", 12), ("4.1", 13), ("4.2", 14), ("0.2", 2), (".1", 1), ("0", 0)])
    func parses(text: String, outs: Int) {
        #expect(Innings.outs(fromNotation: text) == outs)
    }

    @Test(arguments: ["4.3", "4.5", "-1", "a", "", "1.2.3"])
    func rejects(_ text: String) {
        #expect(Innings.outs(fromNotation: text) == nil)
    }

    @Test func formats() {
        #expect(Innings.notation(outs: 14) == "4.2")
        #expect(Innings.notation(outs: 12) == "4")
        #expect(Innings.notation(outs: 1) == "0.1")
    }
}

@Suite("Months off")
struct MonthsOffTests {
    let today = DayStamp(year: 2026, month: 12, day: 3)

    @Test func nothingLoggedIsTwelveOff() {
        let summary = MonthsOff.summary(activeDays: [], today: today)
        #expect(summary.monthsOff == 12)
        #expect(summary.longestRunOff == 12)
        #expect(summary.months.first?.month == MonthStamp(year: 2025, month: 12))
        #expect(summary.months.last?.month == MonthStamp(year: 2026, month: 11))
        #expect(summary.meetsGoal)
    }

    @Test func countsOffMonthsAndLongestRun() {
        // Threw Jan-Aug and Nov 2026. Off: Dec 2025, Sep, Oct 2026. Current month ignored.
        let active = [1, 2, 3, 4, 5, 6, 7, 8, 11, 12].map { DayStamp(year: 2026, month: $0, day: 10) }
        let summary = MonthsOff.summary(activeDays: active, today: today)
        #expect(summary.monthsOff == 3)
        #expect(summary.longestRunOff == 2)
        #expect(!summary.meetsGoal)
    }

    @Test func fourOffButNoneInARowMissesGoal() {
        let off: Set = [1, 3, 5, 7]
        let active = (1...11).filter { !off.contains($0) }.map { DayStamp(year: 2026, month: $0, day: 1) }
            + [DayStamp(year: 2025, month: 12, day: 1)]
        let summary = MonthsOff.summary(activeDays: active, today: today)
        #expect(summary.monthsOff == 4)
        #expect(summary.longestRunOff == 1)
        #expect(!summary.meetsGoal)
    }

    @Test func monthMathWrapsYears() {
        #expect(MonthStamp(year: 2026, month: 1).adding(months: -1) == MonthStamp(year: 2025, month: 12))
        #expect(MonthStamp(year: 2026, month: 12).adding(months: 1) == MonthStamp(year: 2027, month: 1))
    }
}
