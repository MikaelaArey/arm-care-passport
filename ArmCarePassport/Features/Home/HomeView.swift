import SwiftUI
import SwiftData
import PitchRules

struct HomeView: View {
    @Environment(Entitlements.self) private var entitlements
    @Query(sort: \Player.createdAt) private var players: [Player]
    @Query private var customSets: [CustomRuleSet]

    @State private var loggingFor: Player?
    @State private var playerSheet: PlayerSheet?

    var body: some View {
        NavigationStack {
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
                                           ruleSet: RuleSets.resolve(for: player, custom: customSets),
                                           onLog: { loggingFor = player },
                                           onEdit: { playerSheet = .edit(player) })
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(Theme.background)
            .navigationTitle("Arm Care")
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
            #if DEBUG
            .onAppear {
                if DemoData.openLogOnLaunch, loggingFor == nil { loggingFor = players.first }
            }
            #endif
            .sheet(item: $playerSheet) { sheet in
                switch sheet {
                case .new: PlayerEditView(player: nil)
                case .edit(let player): PlayerEditView(player: player)
                }
            }
        }
    }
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

/// Milestone 2 card: who the player is and their last outing. The status (ready / rest)
/// is added in milestone 3.
struct PlayerCard: View {
    let player: Player
    let ruleSet: RuleSet
    let onLog: () -> Void
    let onEdit: () -> Void

    private var lastOuting: Outing? {
        player.outings.max { ($0.dayKey, $0.createdAt) < ($1.dayKey, $1.createdAt) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onEdit) {
                HStack(spacing: 12) {
                    PlayerAvatar(name: player.name, photoData: player.photoData)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(subtitle)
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
            .accessibilityHint("Edit player")

            Text(lastOutingText)
                .font(.subheadline)

            Button(action: onLog) {
                Label("Log Outing", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.primary)
            .accessibilityLabel("Log outing for \(player.firstName)")
        }
        .cardStyle()
    }

    private var subtitle: String {
        var parts = ["Age \(player.age())", player.sport.displayName]
        if let group = player.ageGroup(in: ruleSet) {
            parts.insert(group.label, at: 1)
        }
        return parts.joined(separator: " · ")
    }

    private var lastOutingText: String {
        guard let last = lastOuting else { return "No outings logged yet" }
        var text = "Last outing: \(last.pitches) pitches \(DayFormat.inSentence(last.day))"
        if !last.teamName.isEmpty { text += " · \(last.teamName)" }
        return text
    }
}
