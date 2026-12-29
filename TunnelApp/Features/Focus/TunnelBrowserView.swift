import SwiftData
import SwiftUI
import TunnelKit

struct TunnelBrowserView: View {
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var viewModel: TunnelSessionViewModel
    @ObservedObject var authViewModel: TunnelAuthViewModel

    @State private var controls = TunnelBrowserControls()
    @State private var quickSearchQuery = ""
    @State private var hapticEndTrigger = false
    @State private var hapticBlockTrigger = false

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topStatusBar

                Divider()
                    .overlay(TunnelTheme.hairline)

                ZStack(alignment: .topLeading) {
                    if let url = viewModel.activeTargetURL {
                        TunnelWebView(
                            initialURL: url,
                            platform: viewModel.selectedPlatform,
                            onBlockedNavigation: { reason, path in
                                hapticBlockTrigger.toggle()
                                viewModel.recordBlockedNavigation(reason: reason, blockedPath: path)
                            },
                            onPageTelemetry: { urlString, title in
                                viewModel.updatePageTelemetry(urlString: urlString, title: title)
                            },
                            onControlsReady: { controls = $0 }
                        )
                        .ignoresSafeArea(edges: .bottom)
                    }

                    alignmentStatusPill
                        .padding(.leading, 14)
                        .padding(.top, 12)
                }
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())

            // Bottom Topic Search + Liquid Glass HUD Pill
            VStack(spacing: 10) {
                quickSearchField
                floatingTunnelHUD
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            // Drift Freeze Bottom Sheet
            if viewModel.activeBlockedOverlayReason != nil {
                driftInterceptOverlay
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        controls.pauseAllMedia()
                    }
            }
        }
        .onChange(of: viewModel.activeBlockedOverlayReason) { _, newValue in
            if newValue != nil {
                controls.pauseAllMedia()
            }
        }
        .sheet(isPresented: $viewModel.isStrictUnlockPresented) {
            StrictBuddyUnlockSheet(viewModel: viewModel, authViewModel: authViewModel)
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.88), value: viewModel.activeBlockedOverlayReason)
        .sensoryFeedback(.warning, trigger: hapticBlockTrigger)
        .sensoryFeedback(.impact(weight: .medium), trigger: hapticEndTrigger)
    }

    // MARK: - Top Telemetry Bar
    private var topStatusBar: some View {
        HStack(spacing: 10) {
            Button {
                controls.goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 32, height: 32)
                    .background(TunnelTheme.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                    )
            }
            .accessibilityLabel("Navigate back")

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.currentPageHost.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Text(viewModel.currentPageTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Text("\(viewModel.blockedCount) CUT")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.signal)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(TunnelTheme.signalTint.opacity(0.65))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(TunnelTheme.signal.opacity(0.45), lineWidth: 0.75)
                )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(TunnelTheme.canvas)
    }

    // MARK: - Alignment Pill
    @ViewBuilder
    private var alignmentStatusPill: some View {
        switch viewModel.alignmentBadge {
        case .aligned:
            statusChip(color: TunnelTheme.aligned, bg: TunnelTheme.alignedTint, label: "ALIGNED")
        case .checking:
            statusChip(color: TunnelTheme.inkSecondary, bg: TunnelTheme.surface, label: "VERIFYING")
        case .drifted:
            statusChip(color: TunnelTheme.signal, bg: TunnelTheme.signalTint, label: "DRIFT")
        }
    }

    private func statusChip(color: Color, bg: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(bg.opacity(0.9))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(color.opacity(0.4), lineWidth: 0.75)
        )
    }

    // MARK: - Topic Search Pill
    private var quickSearchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TunnelTheme.inkTertiary)

            TextField("Search topic...", text: $quickSearchQuery)
                .font(.subheadline)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .submitLabel(.search)
                .onSubmit {
                    let trimmed = quickSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let url = TunnelWebRules.entryURL(for: viewModel.selectedPlatform, intent: trimmed)
                    controls.loadURL(url)
                    quickSearchQuery = ""
                }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(TunnelTheme.surface)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
        )
    }

    // MARK: - Liquid Glass Floating HUD
    private var floatingTunnelHUD: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(TunnelTheme.signal)
                .frame(width: 7, height: 7)

            VStack(alignment: .leading, spacing: 2) {
                Text("INTENT LOCKED")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.7)
                    .foregroundStyle(TunnelTheme.signal)

                Text(viewModel.trimmedIntent)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(TunnelFormatter.mmss(viewModel.remainingSeconds))
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkPrimary)

            Button {
                hapticEndTrigger.toggle()
                viewModel.attemptEndSession(in: modelContext)
            } label: {
                Text("End")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(TunnelTheme.signal)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .tunnelGlass(cornerRadius: 28)
    }

    // MARK: - Drift Freeze Bottom Sheet
    private var driftInterceptOverlay: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(Color.black.opacity(0.65))
                .background(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                Capsule()
                    .fill(TunnelTheme.hairlineStrong)
                    .frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity)

                HStack {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(TunnelTheme.signal)
                            .frame(width: 5, height: 5)
                        Text("DRIFT DETECTED")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(TunnelTheme.signal)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(TunnelTheme.signalTint.opacity(0.75))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(TunnelTheme.signal.opacity(0.5), lineWidth: 0.75)
                    )

                    Spacer()

                    Text(TunnelFormatter.mmss(viewModel.remainingSeconds))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(TunnelTheme.inkSecondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Off your intent")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    if !viewModel.blockedExplanation.isEmpty {
                        Text(viewModel.blockedExplanation)
                            .font(.caption)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                            .lineLimit(2)
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(TunnelTheme.aligned)
                                .frame(width: 5, height: 5)
                            Text("INTENT")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.aligned)
                        }
                        Text(viewModel.trimmedIntent)
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)
                    }
                    .padding(14)

                    Divider()
                        .overlay(TunnelTheme.hairline)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(TunnelTheme.signal)
                                .frame(width: 5, height: 5)
                            Text("BLOCKED")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.signal)
                        }
                        Text(
                            !viewModel.blockedItemTitle.isEmpty
                            ? viewModel.blockedItemTitle
                            : (viewModel.blockedURLPath.isEmpty ? "Algorithmic feed blocked" : viewModel.blockedURLPath)
                        )
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                        .lineLimit(2)
                    }
                    .padding(14)
                }
                .tunnelHairlineCard(cornerRadius: 14, background: TunnelTheme.surfaceRecessed)

                VStack(spacing: 10) {
                    Button {
                        if let entryURL = viewModel.activeTargetURL {
                            controls.loadURL(entryURL)
                        }
                        viewModel.dismissBlockedOverlay()
                    } label: {
                        Text("Return to Search")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(TunnelTheme.signal)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        hapticEndTrigger.toggle()
                        viewModel.attemptEndSession(in: modelContext)
                    } label: {
                        Text("End Session")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TunnelTheme.surfaceRecessed)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .tunnelHairlineCard(
                cornerRadius: 24,
                background: TunnelTheme.surface,
                borderColor: TunnelTheme.signal.opacity(0.6)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }
}

private struct StrictBuddyUnlockSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var viewModel: TunnelSessionViewModel
    @ObservedObject var authViewModel: TunnelAuthViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(TunnelTheme.signal)
                        .frame(width: 6, height: 6)
                    Text("STRICT BUDDY KEY")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.signal)
                }

                Spacer()

                Text(TunnelFormatter.mmss(viewModel.remainingSeconds))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Locked until countdown finishes.")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(TunnelTheme.inkPrimary)

                Text("To end early, send a 6-digit approval key to your accountability buddy.")
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("LINKED BUDDY EMAIL")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TunnelTheme.inkTertiary)

                TextField("friend@example.com", text: $authViewModel.buddyEmail)
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .tunnelHairlineCard(cornerRadius: 12, background: TunnelTheme.surface)
            }

            Button {
                Task {
                    await viewModel.requestBuddyUnlockKey(
                        buddyEmail: authViewModel.buddyEmail,
                        authSession: authViewModel.session
                    )
                }
            } label: {
                HStack {
                    Text(viewModel.activeBuddyRequest == nil ? "Request 6-Digit Buddy Key" : "Resend Buddy Key")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if viewModel.isRequestingBuddyKey {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "paperplane")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(TunnelTheme.inkPrimary)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isRequestingBuddyKey)

            if let activeReq = viewModel.activeBuddyRequest {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        authViewModel.session?.mode == .supabase
                            ? "Code dispatched via Supabase Realtime to \(activeReq.buddy_email)."
                            : "Offline demo key generated for \(activeReq.buddy_email): \(activeReq.approval_code)"
                    )
                    .font(.caption)
                    .foregroundStyle(TunnelTheme.aligned)

                    TextField("Enter 6-digit code", text: $viewModel.buddyCodeInput)
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .keyboardType(.numberPad)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .tunnelHairlineCard(cornerRadius: 12, background: TunnelTheme.surface)

                    Button {
                        Task {
                            await viewModel.verifyBuddyCodeAndEndSession(
                                authSession: authViewModel.session,
                                in: modelContext
                            )
                        }
                    } label: {
                        Text("Unlock & End Session")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(TunnelTheme.signal)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if let error = viewModel.strictUnlockError {
                Text(error)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TunnelTheme.signal)
            }

            Spacer()

            Button("Keep Focusing") {
                dismiss()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(TunnelTheme.inkSecondary)
            .frame(maxWidth: .infinity)
            .buttonStyle(.plain)
        }
        .padding(22)
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }
}
