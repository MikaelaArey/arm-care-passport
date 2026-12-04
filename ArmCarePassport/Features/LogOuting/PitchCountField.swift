import SwiftUI

/// A big pitch count: tap the number for the number pad, or use − and + with one thumb.
/// Holding − or + repeats.
struct PitchCountField: View {
    @Binding var value: Int
    var focus: FocusState<Bool>.Binding
    var range: ClosedRange<Int> = 0...300

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title) private var buttonSize: CGFloat = 56
    @State private var text = ""

    var body: some View {
        HStack(spacing: 12) {
            stepButton("minus", label: "Fewer pitches", delta: -1)

            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.system(size: numberSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .focused(focus)
                .accessibilityLabel("Pitch count")
                .accessibilityValue("\(value) pitches")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: set(value + 1)
                    case .decrement: set(value - 1)
                    @unknown default: break
                    }
                }

            stepButton("plus", label: "More pitches", delta: 1)
        }
        .onAppear { syncText() }
        .onChange(of: text) { _, newText in
            let digits = String(newText.filter(\.isNumber).prefix(3))
            if digits != newText { text = digits }
            value = min(Int(digits) ?? 0, range.upperBound)
        }
        .onChange(of: value) { _, _ in syncText() }
    }

    private func stepButton(_ symbol: String, label: String, delta: Int) -> some View {
        Button {
            set(value + delta)
        } label: {
            Image(systemName: symbol)
                .font(.title2.weight(.bold))
                .frame(width: buttonSize, height: buttonSize)
                .background(Theme.brand.opacity(0.15), in: Circle())
                .foregroundStyle(Theme.brand)
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private func set(_ newValue: Int) {
        value = min(max(newValue, range.lowerBound), range.upperBound)
    }

    private func syncText() {
        let wanted = value == 0 ? "" : "\(value)"
        if text != wanted { text = wanted }
    }
}
