import SwiftUI
import SwiftData

@main
struct ArmCarePassportApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var entitlements = Entitlements()
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Player.self, Outing.self, CustomRuleSet.self)
        } catch {
            fatalError("Couldn't open the database: \(error)")
        }
        #if DEBUG
        DemoData.seedIfRequested(container)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(entitlements)
        }
        .modelContainer(container)
    }
}
