import SwiftUI

/// The safety wording shown in onboarding and About. Keep it in one place so both always match.
/// Never call a status "safe"; say "within Pitch Smart guidelines".
enum Safety {
    static let pitchSmartURL = URL(string: "https://www.mlb.com/pitch-smart")!

    static let points: [(icon: String, text: String)] = [
        ("baseball", "The limits in this app are Pitch Smart recommendations from MLB and USA Baseball."),
        ("stethoscope", "They are not medical advice."),
        ("list.bullet.clipboard", "Your league may have stricter mandatory rules. Always follow your league's rules."),
        ("exclamationmark.triangle", "Any arm pain means stop throwing and see a doctor."),
    ]
}

struct SafetyPointsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Safety.points, id: \.text) { point in
                Label {
                    Text(point.text)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: point.icon)
                        .foregroundStyle(Theme.brand)
                        .frame(width: 28)
                }
            }
            Link(destination: Safety.pitchSmartURL) {
                Label("Read Pitch Smart at mlb.com/pitch-smart", systemImage: "arrow.up.right.square")
            }
            .font(.headline)
        }
    }
}
