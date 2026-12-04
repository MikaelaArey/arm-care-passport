import PitchRules

extension Sport {
    var displayName: String {
        switch self {
        case .baseball: "Baseball"
        case .softball: "Softball"
        }
    }
}

extension OutingType {
    var displayName: String {
        switch self {
        case .game: "Game"
        case .bullpen: "Bullpen"
        case .practice: "Practice"
        case .showcase: "Showcase / Tryout"
        }
    }

    var shortName: String {
        switch self {
        case .showcase: "Showcase"
        default: displayName
        }
    }
}
