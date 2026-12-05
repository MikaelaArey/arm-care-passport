import SwiftUI
import SwiftData
import PitchRules

struct SettingsView: View {
    @Environment(Entitlements.self) private var entitlements
    @Query(sort: \Player.createdAt) private var players: [Player]
    @AppStorage(ReminderSettings.restKey) private var remindRestEnds = false
    @AppStorage(ReminderSettings.dailyKey) private var remindDailyLog = false
    @AppStorage(ReminderSettings.dailyMinutesKey) private var dailyMinutes = ReminderSettings.defaultDailyMinutes
    @State private var notificationsDenied = false

    var body: some View {
        List {
            Section {
                Toggle("When rest ends", isOn: permissionGated($remindRestEnds))
                Toggle("Daily \"log today\" reminder", isOn: permissionGated($remindDailyLog))
                if remindDailyLog {
                    DatePicker("Time", selection: dailyTime, displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Reminders")
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rest reminders arrive at 8 AM on the day each player can pitch again. Notifications are created on this phone; nothing is sent anywhere.")
                    if notificationsDenied {
                        Text("Notifications are turned off for Arm Care in iOS Settings.")
                            .foregroundStyle(.red)
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }
            }

            Section {
                if entitlements.canExportCSV {
                    ShareLink(item: CSVFile(text: CSVExporter.csv(players: players), filename: CSVExporter.filename()),
                              preview: SharePreview("Pitch history (CSV)")) {
                        Label("Export History (CSV)", systemImage: "tablecells")
                    }
                    .disabled(players.isEmpty)
                } else {
                    Label("Export History (CSV) – Family unlock", systemImage: "lock.fill")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Your data")
            } footer: {
                Text("Every outing for every player, for a spreadsheet. Your data stays on this phone unless you share it.")
            }

            Section {
                NavigationLink {
                    RuleSetListView()
                } label: {
                    Label("Rule Sets", systemImage: "list.number")
                }
            } footer: {
                Text("Make your own rules, for example your league's mandatory limits.")
            }

            Section {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About & Safety", systemImage: "info.circle")
                }
            }
        }
        .navigationTitle("Settings")
        .task { notificationsDenied = await NotificationScheduler.isDenied() }
    }

    /// Turning a reminder on asks for notification permission first.
    private func permissionGated(_ setting: Binding<Bool>) -> Binding<Bool> {
        Binding {
            setting.wrappedValue
        } set: { on in
            guard on else {
                setting.wrappedValue = false
                return
            }
            Task {
                let allowed = await NotificationScheduler.requestPermission()
                setting.wrappedValue = allowed
                notificationsDenied = !allowed
            }
        }
    }

    private var dailyTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: dailyMinutes / 60, minute: dailyMinutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            dailyMinutes = (parts.hour ?? 19) * 60 + (parts.minute ?? 0)
        }
    }
}

struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Arm Care Passport")
                        .font(.title.weight(.bold))
                    Text("A pitch-count log owned by your family, not the team, so every pitch across every team is counted in one place.")
                }

                VStack(alignment: .leading, spacing: 16) {
                    Text("Important")
                        .font(.title3.weight(.bold))
                    SafetyPointsView()
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Rules")
                        .font(.title3.weight(.bold))
                    Text("Baseball uses \(RuleSets.pitchSmart.name), rules version \(RuleSets.pitchSmart.version). A status of \"Ready\" means within Pitch Smart guidelines for the outings you've logged.")
                    Text("Softball has no official limits. You can set your own.")
                        .foregroundStyle(.secondary)
                }

                Label("Your data stays on this phone. No accounts, no ads, no tracking.", systemImage: "lock.fill")
                    .foregroundStyle(.secondary)

                Text("Version \(version)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
