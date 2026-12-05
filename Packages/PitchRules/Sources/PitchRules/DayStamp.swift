import Foundation

/// A calendar day with no time or time zone ("2026-12-01").
/// Outings are stored as days so time zones and daylight saving can't move them.
public struct DayStamp: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses "yyyy-MM-dd". Returns nil for anything else, including impossible dates.
    public init?(_ key: String) {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        let candidate = DayStamp(year: y, month: m, day: d)
        guard let date = candidate.utcDate, DayStamp(utc: date) == candidate else { return nil }
        self = candidate
    }

    /// The day `date` falls on in `calendar` (the phone's calendar by default).
    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    private init(utc date: Date) {
        self.init(date, calendar: Self.utcCalendar)
    }

    public static func today(calendar: Calendar = .current) -> DayStamp {
        DayStamp(Date(), calendar: calendar)
    }

    public var key: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public var description: String { key }

    public func adding(days: Int) -> DayStamp {
        let date = Self.utcCalendar.date(byAdding: .day, value: days, to: utcDate!)!
        return DayStamp(utc: date)
    }

    /// Whole days from `self` to `other` (positive when `other` is later).
    public func days(until other: DayStamp) -> Int {
        Self.utcCalendar.dateComponents([.day], from: utcDate!, to: other.utcDate!).day!
    }

    /// Start of this day in `calendar`, for display and date pickers.
    public func date(in calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// 1 = Sunday ... 7 = Saturday (Gregorian).
    public var weekday: Int {
        Self.utcCalendar.component(.weekday, from: utcDate!)
    }

    public static func < (lhs: DayStamp, rhs: DayStamp) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let value = DayStamp(raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Bad day: \(raw)")
        }
        self = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }

    private var utcDate: Date? {
        Self.utcCalendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
}

/// A calendar month, used for the months-off tracker.
public struct MonthStamp: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(_ day: DayStamp) {
        self.init(year: day.year, month: day.month)
    }

    public var firstDay: DayStamp {
        DayStamp(year: year, month: month, day: 1)
    }

    public var numberOfDays: Int {
        firstDay.days(until: adding(months: 1).firstDay)
    }

    public func contains(_ day: DayStamp) -> Bool {
        day.year == year && day.month == month
    }

    public func adding(months: Int) -> MonthStamp {
        let index = year * 12 + (month - 1) + months
        return MonthStamp(year: index / 12, month: index % 12 + 1)
    }

    public static func < (lhs: MonthStamp, rhs: MonthStamp) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}
