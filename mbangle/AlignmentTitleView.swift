// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI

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

    private var title: some View {
        Text("MacBook Air 15″")
            .font(.system(size: size, weight: .bold))
            .tracking(size < 35 ? -0.7 : -1.4)
    }

    private var tint: Color {
        if checking { return Color(red: 0.24, green: 0.41, blue: 0.60) }
        return onTarget
            ? Color(red: 0.20, green: 0.56, blue: 0.35)
            : Color(red: 0.70, green: 0.25, blue: 0.25)
    }

    var body: some View {
        title
            .foregroundStyle(Color(red: 0.11, green: 0.11, blue: 0.12))
            .overlay {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(tint.opacity(0.62))
                        .frame(width: geometry.size.width * fill)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .mask(title)
                .opacity(visible ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}
