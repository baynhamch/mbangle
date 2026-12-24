// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI

@main
struct mbangleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("MacBook Air", id: "showcase") {
            ShowcaseView(alignment: delegate.alignment, welcome: delegate.welcome, feedback: delegate.feedback)
                .frame(minWidth: 820, minHeight: 640)
                .preferredColorScheme(.light)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1260, height: 800)
        .windowResizability(.contentMinSize)
        .commands { ShowcaseCommands(alignment: delegate.alignment) }

        Settings {
            FeedbackSettingsView(feedback: delegate.feedback, alignment: delegate.alignment)
        }
        .windowResizability(.contentSize)
    }
}

private struct ShowcaseCommands: Commands {
    @ObservedObject var alignment: AlignmentStore
    @FocusedValue(WelcomeGuide.self) private var guide

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Button("Show Alignment Controls") { alignment.show() }
                .disabled(guide?.isPresented != false)
            Button(alignment.isLive ? "Stop Live Alignment" : "Start Live Alignment") {
                alignment.toggleLive()
            }
            .keyboardShortcut("l", modifiers: [])
            .disabled(guide?.isPresented != false)
        }
        CommandGroup(replacing: .help) {
            Button("Welcome to mbangle") { guide?.isPresented = true }
                .disabled(guide?.isPresented != false)
        }
    }
}
