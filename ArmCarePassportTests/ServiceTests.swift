import Foundation
import SwiftData
import Testing
import UIKit
import PitchRules
@testable import ArmCarePassport

private let monday = DayStamp(year: 2026, month: 5, day: 4)
private let nineTen = RuleSets.pitchSmart.ageGroup(id: "9-10")

private func game(_ day: DayStamp, _ pitches: Int, type: OutingType = .game) -> OutingRecord {
    OutingRecord(day: day, pitches: pitches, type: type)
}

@Suite("Outing impact preview")
struct OutingImpactTests {
    @Test func zeroRestMeansNextDay() {
        let impact = OutingImpact.of(game(monday, 20), existing: [], ruleSet: RuleSets.pitchSmart, ageGroup: nineTen)
        #expect(impact == .canPitchAgain(monday.adding(days: 1), restDays: 0, dailyMax: nil))
    }

    @Test func addsToSameDayOutings() {
        // 15 already logged Monday + 10 more = 25 -> 1 day rest.
        let impact = OutingImpact.of(game(monday, 10), existing: [game(monday, 15)],
                                     ruleSet: RuleSets.pitchSmart, ageGroup: nineTen)
        #expect(impact == .canPitchAgain(monday.adding(days: 2), restDays: 1, dailyMax: nil))
    }

    @Test func flagsOverDailyMax() {
        let impact = OutingImpact.of(game(monday, 80), existing: [], ruleSet: RuleSets.pitchSmart, ageGroup: nineTen)
        #expect(impact == .canPitchAgain(monday.adding(days: 5), restDays: 4, dailyMax: 75))
    }

    @Test func secondDayInARowBlocksThird() {
        let impact = OutingImpact.of(game(monday, 10), existing: [game(monday.adding(days: -1), 10)],
                                     ruleSet: RuleSets.pitchSmart, ageGroup: nineTen)
        #expect(impact == .canPitchAgain(monday.adding(days: 2), restDays: 1, dailyMax: nil))
    }

    @Test func laterOutingsDoNotAffectBackfilledOne() {
        let impact = OutingImpact.of(game(monday, 20), existing: [game(monday.adding(days: 3), 75)],
                                     ruleSet: RuleSets.pitchSmart, ageGroup: nineTen)
        #expect(impact == .canPitchAgain(monday.adding(days: 1), restDays: 0, dailyMax: nil))
    }

    @Test func bullpenAndSoftball() {
        #expect(OutingImpact.of(game(monday, 40, type: .bullpen), existing: [], ruleSet: RuleSets.pitchSmart,
                                ageGroup: nineTen) == .notCounted(.bullpen))
        #expect(OutingImpact.of(game(monday, 40), existing: [], ruleSet: RuleSets.softball,
                                ageGroup: nil) == .noLimits)
    }
}

@MainActor
@Suite("Services")
struct ServiceTests {
    let container: ModelContainer

    init() throws {
        container = try ModelContainer(for: Player.self, Outing.self, CustomRuleSet.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    private func addOuting(_ player: Player, team: String, minutesAgo: Double) {
        let outing = Outing(day: monday, teamName: team, pitches: 20, outs: 3, type: .game)
        outing.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        container.mainContext.insert(outing)
        outing.player = player
    }

    @Test func recentTeamsPreferThisPlayerAndDedupe() throws {
        let context = container.mainContext
        let ava = Player(name: "Ava", birthDay: DayStamp(year: 2016, month: 1, day: 1), sport: .baseball)
        let max = Player(name: "Max", birthDay: DayStamp(year: 2014, month: 1, day: 1), sport: .baseball)
        context.insert(ava)
        context.insert(max)
        addOuting(ava, team: "Thunder 10U", minutesAgo: 30)
        addOuting(ava, team: "School", minutesAgo: 20)
        addOuting(ava, team: "thunder 10u ", minutesAgo: 10)
        addOuting(max, team: "Rec League", minutesAgo: 1)
        addOuting(max, team: "  ", minutesAgo: 2)
        try context.save()

        let outings = try context.fetch(FetchDescriptor<Outing>())
        #expect(RecentTeams.names(from: outings, player: ava) == ["thunder 10u", "School", "Rec League"])
        #expect(RecentTeams.names(from: outings, player: max).first == "Rec League")
    }

    @Test func resolvesRuleSetBySportAndCustomChoice() throws {
        let context = container.mainContext
        let player = Player(name: "Ava", birthDay: DayStamp(year: 2016, month: 1, day: 1), sport: .softball)
        context.insert(player)
        #expect(RuleSets.resolve(for: player, custom: []) == RuleSets.softball)

        player.sport = .baseball
        #expect(RuleSets.resolve(for: player, custom: []) == RuleSets.pitchSmart)

        let league = CustomRuleSet(definition: RuleSets.pitchSmart.duplicated(id: UUID().uuidString, name: "League"))
        context.insert(league)
        player.customRuleSetID = league.id
        #expect(RuleSets.resolve(for: player, custom: [league]).name == "League")
        // A deleted custom set falls back to the default.
        #expect(RuleSets.resolve(for: player, custom: []) == RuleSets.pitchSmart)
    }

    @Test func entitlementsGatePlayersAndExport() {
        let free = Entitlements(hasFamilyUnlock: false)
        #expect(free.canAddPlayer(currentCount: 0))
        #expect(!free.canAddPlayer(currentCount: 1))
        #expect(!free.canExportCSV)
        let family = Entitlements()
        #expect(family.canAddPlayer(currentCount: 50))
        #expect(family.canExportCSV)
    }

    @Test func photoIsDownscaled() throws {
        let big = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000)).image { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
        }
        let data = try #require(PhotoResizer.jpegData(from: big.pngData()!))
        let image = try #require(UIImage(data: data))
        #expect(image.size.width == 512)
        #expect(image.size.height == 256)
    }
}
