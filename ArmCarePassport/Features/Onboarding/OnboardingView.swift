import SwiftUI

/// Three steps: what the app is, the safety notice (must be acknowledged), first player.
/// Pages can't be swiped, so the safety notice can't be skipped.
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var step = 0
    @State private var acknowledged = false
    @State private var addingPlayer = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Group {
                    switch step {
                    case 0: welcome
                    case 1: safety
                    default: firstPlayer
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(step)
                .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
            }
            .clipped()

            VStack(spacing: 12) {
                switch step {
                case 0:
                    Button("Continue") { withAnimation { step = 1 } }
                        .buttonStyle(.primary)
                case 1:
                    Button("Continue") { withAnimation { step = 2 } }
                        .buttonStyle(.primary)
                        .disabled(!acknowledged)
                default:
                    Button("Add Your First Player") { addingPlayer = true }
                        .buttonStyle(.primary)
                    Button("I'll do this later", action: onFinish)
                        .font(.subheadline)
                }
            }
            .padding(24)
        }
        .background(Theme.background)
        .sheet(isPresented: $addingPlayer) {
            PlayerEditView(player: nil) { _ in onFinish() }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "figure.baseball")
                .font(.system(size: 56))
                .foregroundStyle(Theme.brand)
                .accessibilityHidden(true)
            Text("Arm Care Passport")
                .font(.largeTitle.weight(.bold))
            Text("One pitch-count log your family keeps, across every team your kid plays for: travel, school, rec and showcases.")
                .font(.title3)
            Text("Log each outing in seconds. The app answers one question: can my kid pitch today, and how many pitches?")
                .foregroundStyle(.secondary)
            Label("Everything stays on this phone. No accounts, no ads, no tracking.", systemImage: "lock.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var safety: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Before you start")
                .font(.largeTitle.weight(.bold))
            SafetyPointsView()
            Toggle("I understand", isOn: $acknowledged)
                .font(.headline)
                .tint(Theme.brand)
                .cardStyle()
        }
    }

    private var firstPlayer: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 56))
                .foregroundStyle(Theme.brand)
                .accessibilityHidden(true)
            Text("Add your pitcher")
                .font(.largeTitle.weight(.bold))
            Text("Name, birth date and sport. The birth date picks the Pitch Smart age group, and you can change it if your league counts age differently.")
                .font(.title3)
        }
    }
}

#Preview {
    OnboardingView {}
        .modelContainer(for: [Player.self, Outing.self, CustomRuleSet.self], inMemory: true)
}
