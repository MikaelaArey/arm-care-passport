import Foundation

public enum Age {
    /// Whole years old on `day`. A Feb 29 birthday counts as Mar 1 in non-leap years.
    public static func years(birth: DayStamp, on day: DayStamp) -> Int {
        var age = day.year - birth.year
        if (day.month, day.day) < (birth.month, birth.day) { age -= 1 }
        return max(age, 0)
    }
}

/// Innings in baseball notation: "4.2" means 4 and 2/3 innings (14 outs).
public enum Innings {
    public static func outs(fromNotation text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }
        let whole = parts[0].isEmpty ? 0 : Int(parts[0])
        let thirds = parts.count == 2 ? Int(parts[1]) : 0
        guard let whole, let thirds, whole >= 0, (0...2).contains(thirds) else { return nil }
        return whole * 3 + thirds
    }

    public static func notation(outs: Int) -> String {
        let thirds = outs % 3
        return thirds == 0 ? "\(outs / 3)" : "\(outs / 3).\(thirds)"
    }
}
