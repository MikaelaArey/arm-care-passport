import SwiftUI

struct SettingsView: View {
    var body: some View {
        List {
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
