import SwiftData
import SwiftUI
import TunnelKit
#if canImport(FamilyControls)
import FamilyControls
#endif

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("tunnel.hasCompletedOnboarding.v1") private var hasCompletedOnboarding = true
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    @ObservedObject var viewModel: TunnelAuthViewModel
    @StateObject private var shieldManager = TunnelScreenTimeManager()

    @State private var isEditingName = false
    @State private var editedName = ""
    @State private var showSignOutConfirm = false
    @State private var showSafariGuide = false

    private var totalMinutes: Int {
        sessions.reduce(0) { $0 + max($1.elapsedSeconds, 0) } / 60
    }

    private var formattedFocusTime: String {
        let hrs = totalMinutes / 60
        let mins = totalMinutes % 60
        return "\(hrs)h \(String(format: "%02d", mins))m"
    }

    private var totalCuts: Int {
        sessions.reduce(0) { $0 + $1.driftWarningsCount }
    }

    var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
                .padding(.horizontal, 18)
                .padding(.top, 14)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    heroIdentityRow
                    twoColumnTelemetryCard
                    settingsGroupedCard

                    if let shieldNote = shieldManager.statusNote {
                        Text(shieldNote)
                            .font(.caption2)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 28)
                .padding(.bottom, 24)
            }

            bottomAuthAction
                .padding(.horizontal, 18)
                .padding(.bottom, 22)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $viewModel.isAuthPresented) {
            AuthView(viewModel: viewModel)
        }
        .modifier(ProfileFamilyPickerModifier(shieldManager: shieldManager))
        .alert("Safari Feed Stripper", isPresented: $showSafariGuide) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Enable Tunnel — Feed Stripper under Settings -> Safari -> Extensions to block Shorts, Reels, and Explore inside Safari.")
        }
    }

    // MARK: - Top Navigation (< Focus + Sync Pill)
    private var topNavigationBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Focus")
                        .font(.subheadline.weight(.medium))
                }
                .foregroundStyle(TunnelTheme.inkSecondary)
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 6, height: 6)

                Text(statusBadgeLabel)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.aligned)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(TunnelTheme.alignedTint.opacity(0.65))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(TunnelTheme.aligned.opacity(0.35), lineWidth: TunnelTheme.hairlineWidth)
            )
        }
    }

    private var statusBadgeLabel: String {
        if let mode = viewModel.session?.mode {
            return mode == .supabase ? "CLOUD SYNCED" : "KEYCHAIN ACTIVE"
        }
        return "DEVICE READY"
    }

    // MARK: - Hero Identity
    private var heroIdentityRow: some View {
        HStack(spacing: 16) {
            Image("TunnelAperture")
                .resizable()
                .scaledToFill()
                .frame(width: 60, height: 60)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(TunnelTheme.hairline, lineWidth: 1)
                )

            if let user = viewModel.session {
                VStack(alignment: .leading, spacing: 3) {
                    if isEditingName {
                        HStack(spacing: 8) {
                            TextField("Name", text: $editedName)
                                .font(.headline)
                                .foregroundStyle(TunnelTheme.inkPrimary)
                                .textFieldStyle(.plain)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .tunnelHairlineCard(cornerRadius: 8, background: TunnelTheme.surface)

                            Button("Save") {
                                let name = editedName
                                isEditingName = false
                                Task { await viewModel.updateName(name) }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TunnelTheme.signal)
                            .buttonStyle(.plain)
                        }
                    } else {
                        HStack(spacing: 8) {
                            Text(user.displayName)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(TunnelTheme.inkPrimary)

                            Button {
                                editedName = user.displayName
                                isEditingName = true
                            } label: {
                                Image(systemName: "pencil")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(TunnelTheme.inkTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(user.email)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkSecondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Guest Operator")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    Text("Local device storage")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkSecondary)
                }
            }

            Spacer()
        }
    }

    // MARK: - 2-Column Split Stat Card
    private var twoColumnTelemetryCard: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("FOCUS TIME")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Text(formattedFocusTime)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)

            Divider()
                .frame(height: 54)
                .overlay(TunnelTheme.hairline)

            VStack(alignment: .leading, spacing: 6) {
                Text("FEEDS CUT")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Text("\(totalCuts)")
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.signal)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
    }

    // MARK: - Grouped Settings Card
    private var settingsGroupedCard: some View {
        VStack(spacing: 0) {
            Button {
                Task {
                    await shieldManager.requestAuthorizationAndPresentPicker()
                }
            } label: {
                HStack {
                    Text("Blocked Domains")
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                    Spacer()
                    Text(shieldManager.shieldedCount > 0 ? "\(shieldManager.shieldedCount) Locked" : "YouTube, IG, X")
                        .font(.caption)
                        .foregroundStyle(TunnelTheme.inkSecondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 15)
            }
            .buttonStyle(.plain)

            Divider()
                .overlay(TunnelTheme.hairline)
                .padding(.leading, 16)

            Button {
                showSafariGuide = true
            } label: {
                HStack {
                    Text("Safari Extension")
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                    Spacer()
                    Text("Active")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(TunnelTheme.aligned)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 15)
            }
            .buttonStyle(.plain)

            Divider()
                .overlay(TunnelTheme.hairline)
                .padding(.leading, 16)

            HStack {
                Text("AI Intent Gate")
                    .font(TunnelTypography.bodyMedium)
                    .foregroundStyle(TunnelTheme.inkPrimary)
                Spacer()
                Text(viewModel.isAIKeyConfigured ? "Groq Live" : "On-Device")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(viewModel.isAIKeyConfigured ? TunnelTheme.aligned : TunnelTheme.inkSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)

            Divider()
                .overlay(TunnelTheme.hairline)
                .padding(.leading, 16)

            Button {
                dismiss()
                hasCompletedOnboarding = false
            } label: {
                HStack {
                    Text("Calibration Guide")
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                    Spacer()
                    Text("Replay")
                        .font(.caption)
                        .foregroundStyle(TunnelTheme.inkSecondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 15)
            }
            .buttonStyle(.plain)
        }
        .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
    }

    // MARK: - Bottom Action
    @ViewBuilder
    private var bottomAuthAction: some View {
        if viewModel.isSignedIn {
            Button {
                showSignOutConfirm = true
            } label: {
                Text("Sign Out")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TunnelTheme.signal)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(TunnelTheme.surface)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                    )
            }
            .buttonStyle(.plain)
            .confirmationDialog(
                "Sign out of Tunnel?",
                isPresented: $showSignOutConfirm,
                titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive) {
                    Task { await viewModel.signOut() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your saved study notes and session history remain on this device.")
            }
        } else {
            Button {
                viewModel.switchMode(.signIn)
                viewModel.isAuthPresented = true
            } label: {
                Text("Sign In or Create Account")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(TunnelTheme.signal)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ProfileFamilyPickerModifier: ViewModifier {
    @ObservedObject var shieldManager: TunnelScreenTimeManager

    func body(content: Content) -> some View {
        #if canImport(FamilyControls)
        content
            .familyActivityPicker(
                isPresented: $shieldManager.isPickerPresented,
                selection: $shieldManager.activitySelection
            )
            .onChange(of: shieldManager.isPickerPresented) { _, isPresented in
                if !isPresented {
                    shieldManager.applyShieldSelection()
                }
            }
        #else
        content
        #endif
    }
}
