import Foundation

public enum Sport: String, Codable, CaseIterable, Sendable {
    case baseball
    case softball
}

public enum OutingType: String, Codable, CaseIterable, Sendable {
    case game
    case bullpen
    case practice
    case showcase
}

/// "N days rest" for a range of pitches thrown in one day. `maxPitches == nil` means "and up".
public struct RestRange: Codable, Equatable, Sendable {
    public var minPitches: Int
    public var maxPitches: Int?
    public var days: Int

    public init(minPitches: Int, maxPitches: Int?, days: Int) {
        self.minPitches = minPitches
        self.maxPitches = maxPitches
        self.days = days
    }

    public func contains(_ pitches: Int) -> Bool {
        pitches >= minPitches && pitches <= (maxPitches ?? .max)
    }
}

public struct AgeGroupRule: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var minAge: Int
    public var maxAge: Int
    public var dailyMax: Int
    public var rest: [RestRange]
    /// nil = no limit set (or still TODO in the JSON).
    public var inningsPer12Months: Int?
    public var todo: String?

    public init(id: String, label: String, minAge: Int, maxAge: Int, dailyMax: Int,
                rest: [RestRange], inningsPer12Months: Int? = nil, todo: String? = nil) {
        self.id = id
        self.label = label
        self.minAge = minAge
        self.maxAge = maxAge
        self.dailyMax = dailyMax
        self.rest = rest
        self.inningsPer12Months = inningsPer12Months
        self.todo = todo
    }

    /// Days of rest required after throwing `pitches` in one day.
    /// Counts above every range (e.g. 55 for ages 7-8, where the table stops at 50)
    /// use the longest rest in the table, so an over-limit day is never treated lightly.
    public func restDays(forPitches pitches: Int) -> Int {
        guard pitches > 0 else { return 0 }
        if let range = rest.first(where: { $0.contains(pitches) }) {
            return range.days
        }
        return rest.map(\.days).max() ?? 0
    }
}

public struct RuleSet: Codable, Equatable, Sendable, Identifiable {
    public var version: Int
    public var id: String
    public var name: String
    public var source: String?
    public var sport: Sport
    public var hasLimits: Bool
    public var countedOutingTypes: [OutingType]
    /// Most game days in a row allowed. Pitch Smart: 2 (no pitching a 3rd day in a row).
    public var maxConsecutiveGameDays: Int?
    public var notes: String?
    public var ageGroups: [AgeGroupRule]

    public init(version: Int, id: String, name: String, source: String?, sport: Sport,
                hasLimits: Bool, countedOutingTypes: [OutingType], maxConsecutiveGameDays: Int?,
                notes: String? = nil, ageGroups: [AgeGroupRule]) {
        self.version = version
        self.id = id
        self.name = name
        self.source = source
        self.sport = sport
        self.hasLimits = hasLimits
        self.countedOutingTypes = countedOutingTypes
        self.maxConsecutiveGameDays = maxConsecutiveGameDays
        self.notes = notes
        self.ageGroups = ageGroups
    }

    public func counts(_ type: OutingType) -> Bool {
        countedOutingTypes.contains(type)
    }

    public func ageGroup(id: String) -> AgeGroupRule? {
        ageGroups.first { $0.id == id }
    }

    /// The suggested group for an age. Younger than every group uses the youngest group;
    /// older than every group returns nil (no limits apply).
    public func ageGroup(forAge age: Int) -> AgeGroupRule? {
        if let match = ageGroups.first(where: { age >= $0.minAge && age <= $0.maxAge }) {
            return match
        }
        guard let youngest = ageGroups.min(by: { $0.minAge < $1.minAge }), age < youngest.minAge else {
            return nil
        }
        return youngest
    }

    /// A copy for parents to edit, with a fresh id.
    public func duplicated(id newID: String, name newName: String) -> RuleSet {
        var copy = self
        copy.id = newID
        copy.name = newName
        copy.source = nil
        return copy
    }
}

// MARK: - Validation

public enum RuleIssue: Equatable, Sendable, CustomStringConvertible {
    case noAgeGroups
    case badAgeRange(group: String)
    case overlappingAges(String, String)
    case duplicateID(String)
    case badDailyMax(group: String)
    case noRestRanges(group: String)
    case firstRangeNotAtOne(group: String)
    case gapOrOverlap(group: String, afterPitches: Int)
    case openRangeNotLast(group: String)
    case badRange(group: String, minPitches: Int)
    case restDaysDecrease(group: String, atPitches: Int)
    case badConsecutiveDays

    public var description: String {
        switch self {
        case .noAgeGroups: "Add at least one age group."
        case .badAgeRange(let g): "\(g): the youngest age must not be above the oldest."
        case .overlappingAges(let a, let b): "\(a) and \(b) cover some of the same ages."
        case .duplicateID(let id): "Two age groups share the id \(id)."
        case .badDailyMax(let g): "\(g): the daily max must be at least 1."
        case .noRestRanges(let g): "\(g): add at least one rest range."
        case .firstRangeNotAtOne(let g): "\(g): the first rest range must start at 1 pitch."
        case .gapOrOverlap(let g, let p): "\(g): the next range must start right after \(p) pitches."
        case .openRangeNotLast(let g): "\(g): only the last range can be open-ended (\"and up\")."
        case .badRange(let g, let p): "\(g): the range starting at \(p) ends before it starts."
        case .restDaysDecrease(let g, let p): "\(g): rest days go down at \(p) pitches."
        case .badConsecutiveDays: "Days in a row must be at least 1."
        }
    }
}

extension RuleSet {
    /// Problems that would make the engine's answers unreliable. Empty means OK.
    public func validate() -> [RuleIssue] {
        guard hasLimits else { return [] }
        var issues: [RuleIssue] = []
        if ageGroups.isEmpty { issues.append(.noAgeGroups) }
        if let max = maxConsecutiveGameDays, max < 1 { issues.append(.badConsecutiveDays) }

        var seenIDs = Set<String>()
        for group in ageGroups {
            if !seenIDs.insert(group.id).inserted { issues.append(.duplicateID(group.id)) }
            if group.minAge > group.maxAge { issues.append(.badAgeRange(group: group.label)) }
            if group.dailyMax < 1 { issues.append(.badDailyMax(group: group.label)) }
            issues += Self.validateRanges(group)
        }

        let sorted = ageGroups.sorted { $0.minAge < $1.minAge }
        for (a, b) in zip(sorted, sorted.dropFirst()) where b.minAge <= a.maxAge {
            issues.append(.overlappingAges(a.label, b.label))
        }
        return issues
    }

    private static func validateRanges(_ group: AgeGroupRule) -> [RuleIssue] {
        let ranges = group.rest
        guard let first = ranges.first else { return [.noRestRanges(group: group.label)] }
        var issues: [RuleIssue] = []
        if first.minPitches != 1 { issues.append(.firstRangeNotAtOne(group: group.label)) }
        for (index, range) in ranges.enumerated() {
            if let max = range.maxPitches, max < range.minPitches {
                issues.append(.badRange(group: group.label, minPitches: range.minPitches))
            }
            guard index + 1 < ranges.count else { continue }
            let next = ranges[index + 1]
            guard let max = range.maxPitches else {
                issues.append(.openRangeNotLast(group: group.label))
                continue
            }
            if next.minPitches != max + 1 {
                issues.append(.gapOrOverlap(group: group.label, afterPitches: max))
            }
            if next.days < range.days {
                issues.append(.restDaysDecrease(group: group.label, atPitches: next.minPitches))
            }
        }
        return issues
    }
}

// MARK: - Built-in rule sets

public enum BuiltInRules {
    public enum LoadError: Error {
        case missingFile(String)
    }

    /// MLB / USA Baseball Pitch Smart, from Rules/pitchsmart.json.
    public static func pitchSmart() throws -> RuleSet {
        try load("pitchsmart")
    }

    /// "No official limits - set your own", from Rules/softball-default.json.
    public static func softballDefault() throws -> RuleSet {
        try load("softball-default")
    }

    public static func defaultRuleSet(for sport: Sport) throws -> RuleSet {
        switch sport {
        case .baseball: try pitchSmart()
        case .softball: try softballDefault()
        }
    }

    public static func decode(_ data: Data) throws -> RuleSet {
        try JSONDecoder().decode(RuleSet.self, from: data)
    }

    private static func load(_ name: String) throws -> RuleSet {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Rules") else {
            throw LoadError.missingFile(name)
        }
        return try decode(Data(contentsOf: url))
    }
}
