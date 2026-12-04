import Foundation
import SwiftData
import Testing
import PitchRules
@testable import ArmCarePassport

@MainActor
struct ModelTests {
    let container: ModelContainer

    init() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: Player.self, Outing.self, CustomRuleSet.self, configurations: config)
    }

    @Test func outingsBecomeEngineRecords() throws {
        let context = container.mainContext
        let player = Player(name: "Ava Smith", birthDay: DayStamp(year: 2016, month: 6, day: 15), sport: .baseball)
        context.insert(player)
        let outing = Outing(day: DayStamp(year: 2026, month: 5, day: 4), teamName: "Thunder",
                            pitches: 42, outs: 14, type: .showcase, soreness: 1)
        outing.player = player
        context.insert(outing)
        try context.save()

        #expect(player.outings.count == 1)
        #expect(player.records == [OutingRecord(day: DayStamp(year: 2026, month: 5, day: 4), pitches: 42,
                                                outs: 14, type: .showcase, soreness: 1)])
        #expect(outing.inningsText == "4.2")
        #expect(player.firstName == "Ava")
    }

    @Test func deletingPlayerDeletesOutings() throws {
        let context = container.mainContext
        let player = Player(name: "Ava", birthDay: DayStamp(year: 2016, month: 6, day: 15), sport: .baseball)
        context.insert(player)
        let outing = Outing(day: .today(), teamName: "Thunder", pitches: 20, outs: 6, type: .game)
        outing.player = player
        context.insert(outing)
        try context.save()

        context.delete(player)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Outing>()) == 0)
    }

    @Test func ageGroupSuggestionAndOverride() throws {
        let rules = try BuiltInRules.pitchSmart()
        let player = Player(name: "Ava", birthDay: DayStamp(year: 2016, month: 6, day: 15), sport: .baseball)
        let june = DayStamp(year: 2026, month: 6, day: 15)
        #expect(player.ageGroup(in: rules, on: june)?.id == "9-10")
        player.ageGroupOverrideID = "11-12"
        #expect(player.ageGroup(in: rules, on: june)?.id == "11-12")
        player.ageGroupOverrideID = "gone"
        #expect(player.ageGroup(in: rules, on: june)?.id == "9-10")
    }

    @Test func customRuleSetRoundTrips() throws {
        let copy = try BuiltInRules.pitchSmart().duplicated(id: UUID().uuidString, name: "Our League")
        let custom = CustomRuleSet(definition: copy)
        container.mainContext.insert(custom)
        #expect(custom.name == "Our League")
        #expect(custom.definition.id == custom.id.uuidString)
        #expect(custom.definition.ageGroups == copy.ageGroups)
    }
}
