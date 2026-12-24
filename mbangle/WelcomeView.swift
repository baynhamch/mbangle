// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI

/// Dismissing the sheet is the only action that completes first use.
@Observable
final class WelcomeGuide {
    private static let key = "hasSeenWelcome"
    private let defaults: UserDefaults

    var isPresented: Bool {
        didSet {
            if oldValue && !isPresented { defaults.set(true, forKey: Self.key) }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isPresented = defaults.object(forKey: Self.key) as? Bool != true
    }
}

struct WelcomeView: View {
    let target: Double
    let autoFinishEnabled: Bool
    @ObservedObject var feedback: AlignmentFeedback
    @Environment(\.dismiss) private var dismiss

    private var liveInstruction: String {
        autoFinishEnabled
            ? "In Live mode, let go when prompted. Auto Finish returns to the showcase."
            : "In Live mode, let go when prompted. Press L or Escape to stop."
    }

    private var releaseInstruction: String {
        if feedback.soundEnabled && feedback.usesClip {
            return "Stop at the checkmark or the full vocal cue."
        }
        return switch (feedback.soundEnabled, feedback.hapticsEnabled) {
        case (true, true) where feedback.risingTicks: "Listen for rising ticks. Stop at the checkmark or tap."
        case (true, false) where feedback.risingTicks: "Listen for rising ticks. Stop at the checkmark."
        case (true, true): "Stop at the checkmark, tick or tap."
        case (true, false): "Stop at the checkmark or tick."
        case (false, true): "Stop at the checkmark or tap."
        case (false, false): "Stop when you see the checkmark."
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 86, height: 86)
                .accessibilityHidden(true)
            Text("Welcome to mbangle")
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.8)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            Text("Match MacBook lid angles by sound, touch, or sight\nduring Apple Store display resets.")
                .font(.system(size: 15))
                .foregroundStyle(Color(white: 0.33))
                .padding(.top, 5)

            AlignmentExample()
                .padding(.vertical, 18)

            Text("Hold **⌥ Option** or tap **L** for Live mode.\n\(releaseInstruction)\n\(liveInstruction)")
                .font(.system(size: 15))
                .lineSpacing(3)
                .frame(maxWidth: 330)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Hold Option or tap L for Live mode. \(releaseInstruction) \(liveInstruction)")
                .accessibilityIdentifier("welcome-instructions")

            if feedback.isAnyEnabled {
                Button { feedback.preview() } label: {
                    Label("Try feedback", systemImage: "waveform")
                }
                .accessibilityIdentifier("welcome-feedback")
                .accessibilityHint(feedback.hapticsEnabled
                    ? "Rest a finger on a Force Touch trackpad to feel the tap."
                    : "Plays the enabled sounds.")
                .padding(.top, 12)
            }

            if feedback.hapticsEnabled {
                Text("Rest a finger on a Force Touch trackpad to feel the tap.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(white: 0.33))
                    .padding(.top, 7)
            }

            let degrees = String(format: "%.0f°", target)
            Text("To change the \(degrees) target later, press **⌃⌥⇧L**.")
                .font(.system(size: 13))
                .foregroundStyle(Color(white: 0.33))
                .padding(.top, 12)
                .accessibilityLabel("To change the \(degrees) target later, choose Show Alignment Controls in the View menu.")
                .accessibilityIdentifier("welcome-target")

            Button { dismiss() } label: {
                Text("Get Started")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("welcome-start")
            .padding(.top, 18)

            Text("Live alignment requires a supported MacBook.")
                .font(.caption)
                .foregroundStyle(Color(white: 0.36))
                .padding(.top, 10)
        }
        .onDisappear { feedback.cancelPreview() }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 36)
        .padding(.vertical, 22)
        .frame(width: 454)
        .background {
            RadialGradient(colors: [Color.mint.opacity(0.16), .clear],
                           center: .top, startRadius: 0, endRadius: 200)
        }
        .onExitCommand { dismiss() }
    }
}

/// A single silent demonstration. No sensor, calibration or feedback requests.
private struct AlignmentExample: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var replay = 0
    @State private var progress = 0.0
    @State private var aligned = false

    var body: some View {
        HStack(spacing: 18) {
            LidIllustration(progress: reduceMotion ? 1 : progress)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                AlignmentTitleText(size: 22, fill: reduceMotion ? 1 : 0.08 + 0.92 * progress,
                                   onTarget: aligned || reduceMotion, visible: true)
                Label(aligned || reduceMotion ? "Example · On target" : "Example · Adjusting…",
                      systemImage: aligned || reduceMotion ? "checkmark.circle.fill" : "arrow.up.and.down")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(aligned || reduceMotion ? Color(red: 0.12, green: 0.43, blue: 0.26) : .secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Example. Follow the arrow until a checkmark indicates alignment.")
            Spacer(minLength: 0)
            if !reduceMotion {
                Button { replay += 1 } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 29, height: 29)
                        .background(.black.opacity(0.05), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Replay example")
                .accessibilityIdentifier("welcome-replay")
                .help("Replay example")
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 96)
        .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(.black.opacity(0.06)))
        .task(id: replay) {
            guard !reduceMotion else { return }
            progress = 0
            aligned = false
            do {
                try await Task.sleep(for: .milliseconds(450))
                withAnimation(.easeInOut(duration: 1.6)) { progress = 1 }
                try await Task.sleep(for: .milliseconds(1600))
                withAnimation(.easeOut(duration: 0.15)) { aligned = true }
            } catch { return } // The sheet was dismissed or the example restarted.
        }
    }
}

/// A side view of the hinge, rotating about the back edge of the base.
private struct LidIllustration: View {
    let progress: Double

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Circle()
                .trim(from: 0.75, to: 1)
                .stroke(Color.mint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 54, height: 54)
                .offset(x: -24, y: 21)
            Capsule()
                .fill(.linearGradient(colors: [.gray, Color(white: 0.19)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 5, height: 56)
                .rotationEffect(.degrees(6 - 20 * progress), anchor: .bottom)
                .offset(y: -2)
            RoundedRectangle(cornerRadius: 3)
                .fill(.linearGradient(colors: [Color(white: 0.30), .gray], startPoint: .top, endPoint: .bottom))
                .frame(width: 70, height: 6)
                .shadow(color: .black.opacity(0.16), radius: 2, y: 2)
        }
        .padding(.leading, 14)
        .frame(height: 58)
    }
}
