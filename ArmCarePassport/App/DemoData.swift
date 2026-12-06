#if DEBUG
import Foundation
import SwiftData
import PitchRules

/// Debug-only launch arguments for trying screens quickly in the simulator:
///   -demo     replace all data with two sample players and skip onboarding
///   -openLog  open the Log Outing sheet for the first player
///   -openPlayer  open the first player's detail page
///   -openHistory open the first player's history
///   -openRules   open the rule sets list
///   -openShare   open the first player's share card
///   -openSettings open Settings
///   -logPitches N pre-fill the Log Outing sheet's pitch count (for screenshots)
enum DemoData {
    /// Each shortcut fires once per launch, so going back doesn't reopen the page.
    @MainActor static var openLogOnLaunch: Bool { once("-openLog") }
    @MainActor static var openPlayerOnLaunch: Bool { once("-openPlayer") || once("-openHistory", key: "player") }
    @MainActor static var openHistoryOnLaunch: Bool { once("-openHistory") }
    @MainActor static var openRulesOnLaunch: Bool { once("-openRules") }
    @MainActor static var openShareOnLaunch: Bool { once("-openShare") }
    @MainActor static var openSettingsOnLaunch: Bool { once("-openSettings") }

    static var prefillPitches: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-logPitches"), index + 1 < args.count else { return nil }
        return Int(args[index + 1])
    }

    @MainActor private static var used = Set<String>()

    @MainActor private static func once(_ argument: String, key: String? = nil) -> Bool {
        let key = key ?? argument
        guard ProcessInfo.processInfo.arguments.contains(argument), !used.contains(key) else { return false }
        used.insert(key)
        return true
    }

    @MainActor
    static func seedIfRequested(_ container: ModelContainer) {
        guard ProcessInfo.processInfo.arguments.contains("-demo") else { return }
        let context = container.mainContext
        try? context.delete(model: Player.self)
        try? context.delete(model: Outing.self)

        let today = DayStamp.today()
        let ava = Player(name: "Ava Martinez", birthDay: today.adding(days: -(10 * 365 + 40)), sport: .baseball)
        let leo = Player(name: "Leo Martinez", birthDay: today.adding(days: -(13 * 365 + 100)), sport: .baseball)
        context.insert(ava)
        context.insert(leo)

        let samples: [(Player, Int, String, Int, Int, OutingType, Int?)] = [
            (ava, -200, "Thunder 10U", 40, 9, .game, 0),
            (ava, -120, "Thunder 10U", 35, 6, .game, 0),
            (ava, -9, "Thunder 10U", 48, 9, .game, 0),
            (ava, -5, "School", 30, 0, .bullpen, nil),
            (ava, -2, "Thunder 10U", 52, 10, .game, 1),
            (leo, -6, "Lakeview Middle", 64, 12, .game, 0),
            (leo, -1, "Fall Showcase", 18, 3, .showcase, 2),
        ]
        for (player, offset, team, pitches, outs, type, soreness) in samples {
            let outing = Outing(day: today.adding(days: offset), teamName: team, pitches: pitches,
                                outs: outs, type: type, soreness: soreness)
            context.insert(outing)
            outing.player = player
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: "hasOnboarded")
    }
}
#endif
