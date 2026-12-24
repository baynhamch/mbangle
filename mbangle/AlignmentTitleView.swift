// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI

/// Center samples from the reference swatches, in their original Display P3 profile.
enum AlignmentPalette {
    static let approaching = Color(.displayP3, red: 187 / 255, green: 39 / 255, blue: 26 / 255)
    static let aligned = Color(.displayP3, red: 94 / 255, green: 205 / 255, blue: 110 / 255)
    static let checking = Color(red: 0.24, green: 0.41, blue: 0.60)
    static let greenEdge = Color(red: 0.0, green: 0.28, blue: 0.14)
}

/// Quiet, momentary feedback, confined to the glyphs of the existing heading.
struct AlignmentTitleView: View {
    @ObservedObject var alignment: AlignmentStore
    var compact: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        AlignmentTitleText(
            size: compact ? 35 : 42,
            fill: alignment.titleFillFraction,
            onTarget: alignment.isOnTarget,
            visible: alignment.isPeeking && alignment.hasReading,
            checking: alignment.verificationProgress != nil
        )
        .animation(reduceMotion ? nil : .easeOut(duration: 0.07), value: alignment.titleFillFraction)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.07), value: alignment.isOnTarget)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: alignment.isPeeking)
        // Keep the fill and heading together as a single spoken status for VoiceOver.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(alignment.isPeeking
            ? "MacBook Air 15-inch, \(alignment.correction)"
            : "MacBook Air 15-inch")
        .accessibilityIdentifier("alignment-title")
    }
}

/// The welcome example and the live title use the same fill and colors.
struct AlignmentTitleText: View {
    let size: CGFloat
    let fill: Double
    let onTarget: Bool
    let visible: Bool
    var checking = false
    @Environment(\.colorSchemeContrast) private var contrast

    private var title: some View {
        Text("MacBook Air 15″")
            .font(.system(size: size, weight: .bold))
            .tracking(size < 35 ? -0.7 : -1.4)
    }

    private var tint: Color {
        if checking { return AlignmentPalette.checking.opacity(0.62) }
        return onTarget ? AlignmentPalette.aligned : AlignmentPalette.approaching
    }

    var body: some View {
        title
            .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
            .overlay {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(tint)
                        .frame(width: geometry.size.width * fill)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .mask(title)
                .opacity(visible ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // Give the bright green a fine edge on the light background.
            .shadow(color: visible && onTarget ? AlignmentPalette.greenEdge : .clear,
                    radius: contrast == .increased ? 1.2 : 0.55)
    }
}
