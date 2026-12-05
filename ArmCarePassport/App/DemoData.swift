#if DEBUG
import Foundation
import SwiftData
import PitchRules

/// Debug-only launch arguments for trying screens quickly in the simulator:
///   -demo     replace all data with two sample players and skip onboarding
///   -openLog  open the Log Outing sheet for the first player
///   -openPlayer  open the first player's detail page
enum DemoData {
    static var openLogOnLaunch: Bool { ProcessInfo.processInfo.arguments.contains("-openLog") }
    static var openPlayerOnLaunch: Bool { ProcessInfo.processInfo.arguments.contains("-openPlayer") }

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
