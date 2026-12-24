// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI
import UniformTypeIdentifiers

/// Standard macOS settings keep optional cues out of the showcase interface.
struct FeedbackSettingsView: View {
    @ObservedObject var feedback: AlignmentFeedback
    @ObservedObject var alignment: AlignmentStore
    @State private var pull = 0.0
    @State private var showingExtras = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AccessibilityFocusState private var extrasFocused: Bool
    @State private var choosingClip = false
    @State private var clipError = false

    private var clipStatus: String {
        if feedback.usesBundledClip {
            return feedback.clipURL == nil ? "Ay-Oh · Built-in" : "File unavailable · Using Ay-Oh"
        }
        guard let url = feedback.clipURL else { return "No clip selected. Using ticks." }
        return feedback.usesClip ? url.lastPathComponent : "Clip unavailable. Using ticks."
    }

    private var clipDescription: String {
        guard feedback.soundEnabled else { return "Turn on Alignment sound in Settings to use Freddie Mode." }
        if feedback.bundledClipURL != nil && (feedback.clipURL == nil || feedback.usesBundledClip) {
            return "Hear Freddie Mercury’s “Ay-Oh” when the lid settles on target."
        }
        return "Play up to four seconds of your own clip on target."
    }

    private let issuesURL = URL(string: "https://github.com/baynhamch/mbangle/issues")!
    // Official builds bundle the contact address locally. Source builds can omit it.
    private static let feedbackURL: URL? = {
        let address: String
        if let file = Bundle.main.url(forResource: "FeedbackEmail", withExtension: "txt"),
           let contents = try? String(contentsOf: file, encoding: .utf8) {
            address = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            #if DEBUG
            guard ProcessInfo.processInfo.arguments.contains("--mbangle-ui-testing") else { return nil }
            address = "feedback@example.invalid"
            #else
            return nil
            #endif
        }
        guard address.contains("@"), !address.contains(where: \.isWhitespace) else { return nil }
        var link = URLComponents()
        link.scheme = "mailto"
        link.path = address
        link.queryItems = [URLQueryItem(name: "subject", value: "mbangle feedback")]
        return link.url
    }()

    var body: some View {
        Form {
            Section("Live alignment") {
                Toggle(isOn: $alignment.autoFinishEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Auto Finish")
                        Text("Return to the showcase once the lid stays on target. Turn off to keep Live mode open.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityLabel("Auto Finish")
                .accessibilityHint("End Live mode automatically once the lid stays on target.")
                .accessibilityIdentifier("alignment-auto-finish-toggle")
            }

            Section {
                Toggle(isOn: $feedback.soundEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Alignment sound")
                        Text("Play a sound when the lid settles on target.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityLabel("Alignment sound")
                .accessibilityIdentifier("feedback-sound-toggle")

                Toggle(isOn: $feedback.risingTicks) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(feedback.usesClip ? "Approach sounds" : "Rising ticks")
                        Text(feedback.usesClip
                             ? "Play short cues as you move closer to the target."
                             : "Ticks get higher as you move closer to the target.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!feedback.soundEnabled)
                .accessibilityIdentifier("feedback-rising-toggle")

                Toggle(isOn: $feedback.hapticsEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Trackpad tap")
                        Text("Rest a finger on a Force Touch trackpad to feel the tap.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityLabel("Trackpad tap")
                .accessibilityIdentifier("feedback-haptics-toggle")
            } header: {
                Text("Alignment feedback")
            } footer: {
                Text("Sound uses your current audio output and follows its volume and mute setting.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                HStack {
                    Text("Preview the enabled cues.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Try feedback") {
                        feedback.preview()
                    }
                    .disabled(!feedback.isAnyEnabled)
                    .accessibilityIdentifier("feedback-preview")
                    .accessibilityAction(named: "Show extra sound controls") { revealExtras() }
                }
            }

            Section {
                HStack(spacing: 12) {
                    Link(destination: issuesURL) {
                        Label("Report an issue", systemImage: "arrow.up.right.square")
                    }
                    .accessibilityIdentifier("feedback-contact-link")

                    if let feedbackURL = Self.feedbackURL {
                        Link(destination: feedbackURL) {
                            Label("Email feedback", systemImage: "envelope")
                        }
                        .help("Email \(feedbackURL.path)")
                        .accessibilityIdentifier("feedback-email-link")
                    }
                }
                .buttonStyle(.bordered)
            } header: {
                Text("Feedback")
            }
        }
        .toggleStyle(.switch)
        .formStyle(.grouped)
        .frame(width: 460, height: 600)
        .disabled(showingExtras)
        .accessibilityHidden(showingExtras)
        .background {
            SettingsPullObserver(enabled: !showingExtras, onProgress: { pull = $0 }, onReveal: revealExtras)
        }
        .overlay(alignment: .bottom) {
            if showingExtras {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.15)
                        .onTapGesture { closeExtras() }
                        .accessibilityHidden(true)
                    extrasPanel
                        .padding(16)
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            } else if pull > 0 {
                Image(systemName: "mic.fill")
                    .frame(width: 36, height: 36)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().trim(from: 0, to: pull).stroke(Color.accentColor, lineWidth: 2)
                        .rotationEffect(.degrees(-90)))
                    .offset(y: reduceMotion ? -6 : 36 - 48 * pull)
                    .opacity(min(1, pull * 2))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .clipped()
        .fileImporter(isPresented: $choosingClip, allowedContentTypes: [.audio]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                try feedback.chooseClip(url)
            } catch {
                clipError = true
            }
        }
        .alert("Couldn’t open the clip", isPresented: $clipError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Choose a playable audio file on this Mac, such as WAV, M4A or MP3.")
        }
        .onDisappear {
            showingExtras = false
            pull = 0
            feedback.cancelPreview()
        }
    }

    private func revealExtras() {
        feedback.cancelPreview()
        pull = 0
        withAnimation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0.12)) { showingExtras = true }
    }

    private func closeExtras() {
        feedback.cancelPreview()
        pull = 0
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showingExtras = false }
    }

    private var extrasPanel: some View {
        VStack(alignment: .leading, spacing: 15) {
            Toggle(isOn: $feedback.freddieMode) {
                Label("Freddie Mode", systemImage: "mic.fill")
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .disabled(!feedback.soundEnabled)
            .accessibilityLabel("Freddie Mode")
            .accessibilityIdentifier("feedback-freddie-toggle")
            .accessibilityFocused($extrasFocused)

            Text(clipDescription)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if feedback.freddieMode {
                HStack {
                    Text(clipStatus)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .accessibilityIdentifier("feedback-freddie-status")
                    Spacer()
                    if feedback.clipURL != nil {
                        Button(feedback.bundledClipURL == nil ? "Forget" : "Use Built-in") { feedback.forgetClip() }
                            .help("Forget this selection and keep the original file.")
                    }
                    Button("Choose Clip…") {
                        feedback.cancelPreview()
                        choosingClip = true
                    }
                    .accessibilityIdentifier("feedback-freddie-choose")
                }
            }

            Divider()
            HStack {
                Button("Try feedback") { feedback.preview() }
                    .disabled(!feedback.isAnyEnabled)
                    .accessibilityIdentifier("freddie-preview")
                Spacer()
                Button("Done") { closeExtras() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("freddie-done")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .modifier(ExtrasSurface(opaque: reduceTransparency))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 4)
        .onAppear { extrasFocused = true }
    }
}

private struct ExtrasSurface: ViewModifier {
    let opaque: Bool

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if opaque {
            content.background(Color(nsColor: .windowBackgroundColor), in: shape)
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
        }
    }
}
