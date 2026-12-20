// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI

/// Standard macOS settings keep optional cues out of the showcase interface.
struct FeedbackSettingsView: View {
    @ObservedObject var feedback: AlignmentFeedback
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
            Section {
                Toggle(isOn: $feedback.soundEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Confirmation sound")
                        Text("A quiet tick when the lid reaches its target.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityLabel("Confirmation sound")
                .accessibilityIdentifier("feedback-sound-toggle")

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
        .frame(width: 440, height: 460)
    }
}
