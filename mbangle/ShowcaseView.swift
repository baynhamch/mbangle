// Nick Conant-Hiley
// Designed by Nick in Burlington

import SwiftUI
import AppKit

private enum ShowcaseStyle {
    static let background = Color(red: 0.95, green: 0.95, blue: 0.95)
    static let ink = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let secondary = Color(red: 0.43, green: 0.43, blue: 0.45)
}

/// Product text, cards, sheets and controls are native views. The main card uses
/// bundled high-resolution photography; see docs/ASSETS.md for its source.
struct ShowcaseView: View {
    @ObservedObject var alignment: AlignmentStore
    @Bindable var welcome: WelcomeGuide
    let feedback: AlignmentFeedback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var detail: ShowcaseDetail?
    @State private var hoveringAdjustment = false
    @FocusState private var adjustmentFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                ShowcaseStyle.background
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        header(compact: geometry.size.width < 1000)
                        productCards(height: min(410, max(320, geometry.size.width * 0.325)))
                        footer
                    }
                    .frame(maxWidth: 1030)
                    .padding(.horizontal, geometry.size.width < 1000 ? 44 : 70)
                    .padding(.top, geometry.size.height < 720 ? 48 : 72)
                    .padding(.bottom, 76)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
                }
                .scrollIndicators(.hidden)
                .disabled(alignment.isExpanded)
                .accessibilityHidden(alignment.isExpanded)

                if alignment.isExpanded {
                    Color.black.opacity(0.035)
                        .contentShape(Rectangle())
                        .onTapGesture { alignment.hide() }
                        .accessibilityHidden(true)
                    AlignmentTray(alignment: alignment)
                        .frame(width: min(640, geometry.size.width - 48))
                        .padding(.bottom, 18)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .zIndex(1)
                } else {
                    Button { alignment.show() } label: {
                        Label("Adjust screen", systemImage: "laptopcomputer")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(hoveringAdjustment ? ShowcaseStyle.ink : ShowcaseStyle.secondary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.regularMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(.black.opacity(hoveringAdjustment ? 0.15 : 0.08)))
                            .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .focused($adjustmentFocused)
                    .onHover { hoveringAdjustment = $0 }
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: hoveringAdjustment)
                    .accessibilityLabel("Adjust screen")
                    .accessibilityHint("Show the current angle, follow alignment guidance, or save a target position.")
                    .accessibilityIdentifier("alignment-reveal")
                    .help("Adjust screen · ⌃⌥⇧L. Hold Option for a quick check.")
                    .padding(.bottom, 18)
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.86), value: alignment.isExpanded)
            .clipped()
        }
        .foregroundStyle(ShowcaseStyle.ink)
        .background(ShowcaseWindowSetup())
        .focusedSceneValue(detail == nil ? welcome : nil)
        .sheet(isPresented: $welcome.isPresented) {
            WelcomeView(target: alignment.target, feedback: feedback)
        }
        .sheet(item: $detail) { selected in
            ShowcaseDetailSheet(detail: selected)
        }
        .onDisappear { alignment.dismiss() }
        .onChange(of: detail) { _, selected in
            if selected != nil { alignment.dismiss() }
        }
        .onChange(of: alignment.isExpanded) { _, expanded in
            adjustmentFocused = !expanded && NSApp.isActive
                && NSApp.keyWindow?.identifier?.rawValue == "mbangle-showcase"
                && detail == nil && !welcome.isPresented
        }
    }

    private func header(compact: Bool) -> some View {
        HStack(alignment: .top, spacing: 30) {
            VStack(alignment: .leading, spacing: 5) {
                AlignmentTitleView(alignment: alignment, compact: compact)
                Text("M5 chip")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ShowcaseStyle.secondary)
                HStack(spacing: 6) {
                    ForEach(Array([Color(red: 0.72, green: 0.80, blue: 0.83), Color(red: 0.87, green: 0.87, blue: 0.87), Color(red: 0.89, green: 0.85, blue: 0.76), Color(red: 0.18, green: 0.20, blue: 0.24)].enumerated()), id: \.offset) { _, color in
                        Circle().fill(color)
                            .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 0.75))
                            .frame(width: 11, height: 11)
                    }
                }
                .padding(.top, 9)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Finishes: sky blue, silver, starlight, midnight")
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 3) {
                Text("From $1,499 or $124.91/mo. for 12 mo.ᴬ")
                Text("Lease from $28.99/mo.\nfor 36 mo. with Apple Upgrade^")
            }
            .font(.system(size: compact ? 16 : 19, weight: .semibold))
            .foregroundStyle(Color(white: 0.28))
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: compact ? 302 : 350, alignment: .leading)
            .padding(.top, 6)
        }
    }

    private func productCards(height: CGFloat) -> some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 850
            HStack(spacing: 22) {
                Button { detail = .pricing } label: {
                    VStack(spacing: 0) {
                        Spacer(minLength: 10)
                        ProductLaptopView()
                            .frame(maxWidth: 410)
                            .padding(.horizontal, compact ? 24 : 50)
                        Spacer(minLength: 10)
                        HStack {
                            Text("See pricing & offers")
                                .font(.system(size: compact ? 20 : 24, weight: .bold))
                                .tracking(-0.6)
                            Spacer()
                            CardArrow()
                        }
                    }
                    .padding(compact ? 18 : 26)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .showcaseCard()
                }
                .buttonStyle(ShowcaseCardButtonStyle())
                .accessibilityIdentifier("pricing-card")
                .frame(width: (geometry.size.width - 22) * 0.67)

                VStack(spacing: 22) {
                    Button { detail = .compare } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            Spacer(minLength: 0)
                            Image(systemName: "desktopcomputer.and.macbook")
                                .font(.system(size: compact ? 29 : 33, weight: .regular))
                                .accessibilityHidden(true)
                            HStack(alignment: .bottom) {
                                Text("Compare models")
                                    .font(.system(size: compact ? 17 : 20, weight: .bold))
                                    .tracking(-0.5)
                                Spacer(minLength: 2)
                                CardArrow()
                            }
                        }
                        .padding(compact ? 18 : 26)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .showcaseCard()
                    }
                    .buttonStyle(ShowcaseCardButtonStyle())
                    .accessibilityIdentifier("compare-card")

                    Button { detail = .upgrade } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            Spacer(minLength: 0)
                            HStack(spacing: 1) {
                                Image(systemName: "apple.logo")
                                Text("Upgrade").tracking(-1.4)
                            }
                            .font(.system(size: compact ? 24 : 31, weight: .medium))
                            .foregroundStyle(LinearGradient(colors: [Color(red: 0.45, green: 0.13, blue: 0.73), .pink, Color(red: 0.79, green: 0.05, blue: 0.04)], startPoint: .leading, endPoint: .trailing))
                            HStack(alignment: .bottom) {
                                Text("Discover a new way to get your Mac")
                                    .font(.system(size: compact ? 16 : 19, weight: .bold))
                                    .tracking(-0.5)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 2)
                                CardArrow()
                            }
                        }
                        .padding(compact ? 18 : 26)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .showcaseCard()
                    }
                    .buttonStyle(ShowcaseCardButtonStyle())
                    .accessibilityIdentifier("upgrade-card")
                }
            }
        }
        .frame(height: height)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            Button { detail = .disclaimers } label: {
                Text("◊ See disclaimers")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(red: 0.0, green: 0.37, blue: 0.73))
            }
            .buttonStyle(.plain)
            Divider().overlay(.black.opacity(0.02))
            Text("^ Apple Upgrade Lease: This offer is for a consumer lease, not a purchase or loan. Lease provided by Klarna. 12-, 24-, or 36-month terms. Your first monthly payment is due approximately 30 days after device is shipped or available for pickup. Lease approval is subject to eligibility and is based on creditworthiness. Monthly payments are based on the selected device and lease term.")
                .font(.system(size: 11))
                .foregroundStyle(ShowcaseStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8)
    }
}

/// Crop the whitespace in the unmodified product asset at render time.
private struct ProductLaptopView: View {
    private let crop = CGRect(x: 330, y: 455, width: 1145, height: 773)
    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / crop.width
            Image("MacBookAir")
                .resizable()
                .interpolation(.high)
                .frame(width: 1808 * scale, height: 1680 * scale)
                .offset(x: -crop.minX * scale, y: -crop.minY * scale)
        }
        .aspectRatio(crop.width / crop.height, contentMode: .fit)
        .clipped()
        .accessibilityLabel("MacBook Air with a gold abstract wallpaper")
    }
}

private struct CardArrow: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(ShowcaseStyle.secondary)
            .frame(width: 30, height: 30)
            .background(Color(white: 0.96), in: Circle())
            .accessibilityHidden(true)
    }
}

private extension View {
    func showcaseCard() -> some View {
        self.background(.white, in: RoundedRectangle(cornerRadius: 29, style: .continuous))
            .compositingGroup()
            .shadow(color: .black.opacity(0.10), radius: 9, x: 0, y: 5)
            .shadow(color: .black.opacity(0.035), radius: 2, x: 0, y: 0)
            .contentShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
    }
}

private struct ShowcaseCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.99 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private struct AlignmentTray: View {
    @ObservedObject var alignment: AlignmentStore
    @FocusState private var closeFocused: Bool

    private var statusColor: Color {
        !alignment.hasReading ? ShowcaseStyle.secondary : (alignment.isOnTarget ? Color(red: 0.12, green: 0.48, blue: 0.29) : ShowcaseStyle.ink)
    }

    private var statusSymbol: String {
        guard alignment.hasReading else { return "waveform.slash" }
        if alignment.isOnTarget { return "checkmark.circle.fill" }
        return (alignment.angle ?? 0) > alignment.target ? "arrow.up" : "arrow.down"
    }

    private var currentAngleText: String {
        guard alignment.hasReading, let angle = alignment.angle else { return "—" }
        return String(format: "%.1f°", angle)
    }

    private var guidance: String {
        guard alignment.hasReading else {
            return alignment.isSensorAvailable
                ? "Waiting for a fresh reading from this MacBook."
                : "Live guidance requires a supported MacBook. You can still change the target."
        }
        if alignment.isOnTarget { return "Your screen matches the saved target." }
        return (alignment.angle ?? 0) > alignment.target
            ? "Gently open the screen to reach your target."
            : "Gently close the screen to reach your target."
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Adjust your screen")
                        .font(.system(size: 21, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Move the screen until it matches your target.")
                        .font(.system(size: 13))
                        .foregroundStyle(ShowcaseStyle.secondary)
                }
                Spacer(minLength: 0)
                Button { alignment.hide() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 32, height: 32)
                        .background(.black.opacity(0.05), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .focused($closeFocused)
                .accessibilityLabel("Close screen adjustments")
                .accessibilityIdentifier("alignment-hide")
                .help("Close adjustments · Esc")
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 18)

            HStack(spacing: 14) {
                Image(systemName: statusSymbol)
                    .font(.system(size: 26, weight: .medium))
                    .frame(width: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(alignment.correction)
                        .font(.system(size: 23, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("alignment-status")
                    Text(guidance)
                        .font(.system(size: 13))
                        .foregroundStyle(ShowcaseStyle.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(statusColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(statusColor.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .padding(.horizontal, 24)

            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Current angle")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(ShowcaseStyle.secondary)
                    Text(currentAngleText)
                        .font(.system(size: 36, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(statusColor)
                        .accessibilityIdentifier("live-angle")
                        .accessibilityHint("The current screen angle in degrees. It updates as you move the screen.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().frame(height: 62)

                VStack(alignment: .trailing, spacing: 7) {
                    Text("Target angle")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(ShowcaseStyle.secondary)
                    HStack(spacing: 10) {
                        adjustButton(symbol: "minus", label: "Decrease target angle", step: -1)
                        Text(String(format: "%.0f°", alignment.target))
                            .font(.system(size: 28, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .frame(minWidth: 76)
                            .accessibilityIdentifier("target-angle")
                            .accessibilityHint("Your saved target in degrees. Use the minus and plus buttons to change it.")
                        adjustButton(symbol: "plus", label: "Increase target angle", step: 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            AlignmentScale(angle: alignment.hasReading ? alignment.angle : nil,
                           target: alignment.target, tolerance: alignment.tolerance,
                           onTarget: alignment.isOnTarget)
                .frame(height: 12)
                .accessibilityHidden(true)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

            HStack(spacing: 12) {
                Button { alignment.setCurrentAsTarget() } label: {
                    Label("Save current position", systemImage: "bookmark")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(!alignment.hasReading)
                .accessibilityHint("Saves the current screen position as your target for next time.")
                .accessibilityIdentifier("set-current-angle")
                .help("Save current position · C")

                Spacer(minLength: 0)

                Button("Use default \(String(format: "%.0f°", AlignmentStore.defaultTarget))") {
                    alignment.resetTargetToDefault()
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .accessibilityIdentifier("reset-target")
            }
            .padding(.horizontal, 24)

            HStack(spacing: 6) {
                if let confirmation = alignment.targetConfirmation {
                    Label(confirmation, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color(red: 0.12, green: 0.48, blue: 0.29))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(confirmation)
                        .accessibilityIdentifier("target-confirmation")
                } else {
                    Text("Your target is saved for next time.")
                        .foregroundStyle(ShowcaseStyle.secondary)
                }
                Spacer(minLength: 0)
            }
            .font(.system(size: 12))
            .frame(minHeight: 18, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 9)
            .padding(.bottom, 20)

            Divider().opacity(0.55)
            HStack {
                Text("Hold ⌥ for a quick check")
                    .font(.system(size: 12))
                    .foregroundStyle(ShowcaseStyle.secondary)
                    .accessibilityLabel("Hold Option for a quick check")
                Spacer()
                Button("Done") { alignment.hide() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .fontWeight(.medium)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("alignment-done")
                    .help("Close adjustments · Esc")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 1))
        .shadow(color: .black.opacity(0.15), radius: 24, x: 0, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Screen alignment")
        .accessibilityIdentifier("alignment-tray")
        .onAppear { closeFocused = true }
    }

    private func adjustButton(symbol: String, label: String, step: Double) -> some View {
        Button { alignment.adjustTarget(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 38, height: 36)
                .background(.black.opacity(0.055), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(step < 0 ? alignment.target <= 0 : alignment.target >= 180)
        .accessibilityLabel(label)
        .accessibilityHint("Changes the saved target by one degree. You can also use the up and down arrow keys.")
        .help("\(label) by 1°")
    }
}

private struct AlignmentScale: View {
    var angle: Double?
    var target: Double
    var tolerance: Double
    var onTarget: Bool
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack {
                Capsule().fill(.black.opacity(0.08)).frame(height: 3)
                Capsule().fill(Color.green.opacity(0.18))
                    .frame(width: min(width, max(8, width * tolerance / 5)), height: 7)
                Rectangle().fill(.black.opacity(0.25)).frame(width: 1, height: 12)
                if let angle {
                    Circle().fill(onTarget ? Color(red: 0.12, green: 0.48, blue: 0.29) : ShowcaseStyle.ink)
                        .frame(width: 7, height: 7)
                        .offset(x: CGFloat(min(5, max(-5, angle - target))) / 10 * (width - 8))
                }
            }
            .frame(width: width, height: geometry.size.height)
        }
    }
}

private enum ShowcaseDetail: String, Identifiable {
    case pricing, compare, upgrade, disclaimers
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pricing: "Pricing & offers"
        case .compare: "Compare models"
        case .upgrade: "Apple Upgrade"
        case .disclaimers: "Disclaimers"
        }
    }
}

private struct ShowcaseDetailSheet: View {
    let detail: ShowcaseDetail
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Text(detail.title).font(.system(size: 28, weight: .bold)).tracking(-0.8)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(.black.opacity(0.05), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close details")
            }
            switch detail {
            case .pricing:
                Text("MacBook Air 15″ · M5 chip").font(.headline).foregroundStyle(.secondary)
                Text("From $1,499").font(.system(size: 38, weight: .semibold))
                Text("Or $124.91/mo. for 12 months.ᴬ")
                Divider()
                Text("Apple Upgrade").font(.headline)
                Text("Lease from $28.99/mo. for 36 months.^")
            case .compare:
                HStack(alignment: .top, spacing: 30) {
                    modelOption(size: "13″", caption: "A smaller footprint.")
                    modelOption(size: "15″", caption: "More room for what you love.")
                }
            case .upgrade:
                Text("Discover a new way to get your Mac.").font(.title2.weight(.semibold))
                Text("Lease from $28.99/mo. for 36 months.^").font(.title3)
                Text("12-, 24-, or 36-month lease terms. Lease provided by Klarna.")
                Text("This offer is for a consumer lease, not a purchase or loan.").foregroundStyle(.secondary)
            case .disclaimers:
                Text("Apple Upgrade Lease").font(.headline)
                Text("This offer is for a consumer lease, not a purchase or loan. Lease provided by Klarna. 12-, 24-, or 36-month terms. Your first monthly payment is due approximately 30 days after device is shipped or available for pickup. Lease approval is subject to eligibility and is based on creditworthiness. Monthly payments are based on the selected device and lease term.")
                    .foregroundStyle(.secondary)
                Text("Prices and lease terms are examples for this showcase.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Done") { dismiss() }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(36)
        .frame(width: 560)
        .background(ShowcaseStyle.background)
    }

    private func modelOption(size: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "laptopcomputer").font(.system(size: size == "15″" ? 62 : 52, weight: .ultraLight))
                .frame(height: 75, alignment: .bottom)
            Text("MacBook Air \(size)").font(.headline)
            Text(caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ShowcaseWindowSetup: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.identifier = NSUserInterfaceItemIdentifier("mbangle-showcase")
            window?.title = "MacBook Air"
            window?.backgroundColor = NSColor(white: 0.95, alpha: 1)
            window?.titlebarAppearsTransparent = true
        }
    }
}
