import SwiftUI

extension StatusTone {
    var color: Color {
        switch self {
        case .ready: Theme.brand
        case .rest: Color(.systemRed)
        case .neutral: Color(.systemGray)
        }
    }

    var icon: String {
        switch self {
        case .ready: "checkmark.circle.fill"
        case .rest: "pause.circle.fill"
        case .neutral: "info.circle.fill"
        }
    }
}

/// The ready / rest card. Color is always paired with an icon and a text label.
struct StatusCardView: View {
    let summary: StatusSummary
    let name: String
    /// Compact (home screen) shows at most two hints.
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let checkArm = summary.checkArm {
                Label(checkArm, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.2), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Label(summary.label.uppercased(), systemImage: summary.tone.icon)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(summary.tone.color)

            Text(summary.headline)
                .font(.system(.title, design: .rounded).weight(.bold))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(summary.details, id: \.self) { detail in
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(summary.warnings, id: \.self) { warning in
                Label {
                    Text(warning)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                .font(.subheadline.weight(.medium))
            }

            let hints = compact ? Array(summary.hints.prefix(2)) : summary.hints
            if !hints.isEmpty {
                Divider()
                ForEach(hints, id: \.self) { hint in
                    Label(hint, systemImage: "arrow.forward.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(summary.tone.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(summary.tone.color.opacity(0.35), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summary.spoken(name: name))
    }
}
