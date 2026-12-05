import SwiftUI
import SwiftData
import PitchRules

/// Preview of the status card, shared as an image (with the text as the message) or as text only.
struct ShareStatusView: View {
    let player: Player
    let today: DayStamp

    @Environment(\.dismiss) private var dismiss
    @Query private var customSets: [CustomRuleSet]
    @State private var image: Image?

    private var card: ShareCard {
        ShareCard.make(status: PlayerStatus(player: player, customSets: customSets, today: today),
                       lastOuting: player.lastOuting)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ShareCardView(card: card)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
                        .environment(\.colorScheme, .light)
                    Text("Shares \(player.firstName)'s first name, status and last outing. No photo, birth date or soreness.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("Share Status")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if let image {
                        ShareLink(item: image, message: Text(card.text),
                                  preview: SharePreview("\(player.firstName)'s status", image: image)) {
                            Label("Share Card", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.primary)
                    }
                    ShareLink(item: card.text) {
                        Label("Share as Text", systemImage: "text.bubble")
                            .font(.headline)
                    }
                }
                .padding()
                .background(.bar)
            }
            .task(id: card) { render() }
        }
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: ShareCardView(card: card)
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, .large))
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            image = Image(uiImage: uiImage)
        }
    }
}

/// The card itself, at a fixed width so the shared image looks the same on every phone.
struct ShareCardView: View {
    let card: ShareCard

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Arm Care Passport", systemImage: "figure.baseball")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.brand)
                Spacer()
                Text("As of \(card.asOf)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(card.name)
                .font(.system(size: 34, weight: .bold, design: .rounded))

            VStack(alignment: .leading, spacing: 8) {
                Label(card.label.uppercased(), systemImage: card.tone.icon)
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(card.tone.color)
                Text(card.headline)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(card.details, id: \.self) { detail in
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(card.warnings, id: \.self) { warning in
                    Label {
                        Text(warning)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    .font(.subheadline.weight(.medium))
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(card.tone.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if let lastOuting = card.lastOuting {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last outing")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(lastOuting)
                        .font(.subheadline)
                }
            }

            Text("Logged by family. Rules: \(card.ruleSetName). Not medical advice; follow your league's rules.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(width: 360, alignment: .leading)
        .background(Color.white)
        .foregroundStyle(Color.black)
    }
}
