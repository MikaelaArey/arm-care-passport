import SwiftUI

struct RootView: View {
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    var body: some View {
        if hasOnboarded {
            HomeView()
        } else {
            OnboardingView { hasOnboarded = true }
        }
    }
}

#Preview {
    RootView()
        .environment(Entitlements())
        .modelContainer(for: [Player.self, Outing.self, CustomRuleSet.self], inMemory: true)
}
