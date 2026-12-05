import SwiftUI
import SwiftData
import PitchRules

struct HomeView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Player.createdAt) private var players: [Player]
    @Query private var customSets: [CustomRuleSet]

    @State private var today = DayStamp.today()
    @State private var loggingFor: Player?
    @State private var playerSheet: PlayerSheet?
    @State private var path = NavigationPath()
    @State private var sharingFor: Player?
    @AppStorage(ReminderSettings.restKey) private var remindRestEnds = false
    @AppStorage(ReminderSettings.dailyKey) private var remindDailyLog = false
    @AppStorage(ReminderSettings.dailyMinutesKey) private var dailyMinutes = ReminderSettings.defaultDailyMinutes

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if players.isEmpty {
                    ContentUnavailableView {
                        Label("No players yet", systemImage: "figure.baseball")
                    } description: {
                        Text("Add your pitcher to start logging outings.")
                    } actions: {
                        Button("Add Player") { playerSheet = .new }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(players) { player in
                                PlayerCard(player: player,
                                           status: PlayerStatus(player: player, customSets: customSets, today: today),
                                           onLog: { loggingFor = player },
                                           onShare: { sharingFor = player })
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(Theme.background)
            .navigationTitle("Arm Care")
            .navigationDestination(for: Player.self) { player in
                PlayerDetailView(player: player, today: today)
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .ruleSets: RuleSetListView()
                case .settings: SettingsView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        playerSheet = .new
                    } label: {
                        Image(systemName: "person.badge.plus")
                    }
                    .accessibilityLabel("Add player")
                    .disabled(!entitlements.canAddPlayer(currentCount: players.count))
                }
            }
            .sheet(item: $loggingFor) { player in
                LogOutingView(player: player)
            }
            .sheet(item: $sharingFor) { player in
                ShareStatusView(player: player, today: today)
            }
            // Re-plan notifications whenever outings, players or reminder settings change.
            .task(id: reminderPlan) {
                await NotificationScheduler.sync(rest: reminderPlan.rest, restEnabled: reminderPlan.restEnabled,
                                                 dailyMinutes: reminderPlan.dailyMinutes)
            }
            .sheet(item: $playerSheet) { sheet in
                switch sheet {
                case .new: PlayerEditView(player: nil)
                case .edit(let player): PlayerEditView(player: player)
                }
            }
            // Status depends on the date, so refresh it after midnight or when coming back to the app.
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                today = .today()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { today = .today() }
            }
            #if DEBUG
            .onAppear {
                if DemoData.openLogOnLaunch { loggingFor = players.first }
                if DemoData.openPlayerOnLaunch, let first = players.first { path.append(first) }
                if DemoData.openRulesOnLaunch { path.append(HomeRoute.ruleSets) }
                if DemoData.openSettingsOnLaunch { path.append(HomeRoute.settings) }
                if DemoData.openShareOnLaunch { sharingFor = players.first }
            }
            #endif
        }
    }
}

private struct ReminderPlan: Hashable {
    var rest: [RestReminder]
    var restEnabled: Bool
    var dailyMinutes: Int?
}

extension HomeView {
    private var reminderPlan: ReminderPlan {
        ReminderPlan(rest: remindRestEnds ? Reminders.restReminders(players: players, customSets: customSets, today: today) : [],
                     restEnabled: remindRestEnds,
                     dailyMinutes: remindDailyLog ? dailyMinutes : nil)
    }
}

enum HomeRoute: Hashable {
    case ruleSets
    case settings
}

enum PlayerSheet: Identifiable {
    case new
    case edit(Player)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let player): player.id.uuidString
        }
    }
}

struct PlayerCard: View {
    let player: Player
    let status: PlayerStatus
    let onLog: () -> Void
    let onShare: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink(value: player) {
                HStack(spacing: 12) {
                    PlayerAvatar(name: player.name, photoData: player.photoData)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(PlayerText.subtitle(player, ageGroup: status.ageGroup, today: status.today))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows details and history")

            StatusCardView(summary: status.summary, name: player.firstName, compact: true)

            Text(PlayerText.lastOuting(player, today: status.today))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button(action: onLog) {
                    Label("Log Outing", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.primary)
                .accessibilityLabel("Log outing for \(player.firstName)")

                Button(action: onShare) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .frame(width: 50, height: 50)
                        .background(Theme.brand.opacity(0.15), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(Theme.brand)
                }
                .accessibilityLabel("Share \(player.firstName)'s status")
            }
        }
        .cardStyle()
    }
}

enum PlayerText {
    static func subtitle(_ player: Player, ageGroup: AgeGroupRule?, today: DayStamp) -> String {
        var parts = ["Age \(player.age(on: today))", player.sport.displayName]
        if let ageGroup { parts.insert(ageGroup.label, at: 1) }
        return parts.joined(separator: " · ")
    }

    static func lastOuting(_ player: Player, today: DayStamp) -> String {
        guard let last = player.lastOuting else { return "No outings logged yet" }
        var text = "Last outing: \(last.pitches) pitches \(DayFormat.inSentence(last.day, today: today))"
        if !last.teamName.isEmpty { text += " · \(last.teamName)" }
        return text
    }
}
