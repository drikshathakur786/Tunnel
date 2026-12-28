import SwiftData
import SwiftUI
import TunnelKit

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    @ObservedObject var viewModel: TunnelAuthViewModel

    @State private var isEditingName = false
    @State private var editedName = ""
    @State private var showSignOutConfirm = false

    private var totalMinutes: Int {
        sessions.reduce(0) { $0 + max($1.elapsedSeconds, 0) } / 60
    }

    private var totalCuts: Int {
        sessions.reduce(0) { $0 + $1.driftWarningsCount }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                topBar
                operatorCard
                preferencesSection
                telemetrySummaryRow

                if viewModel.isSignedIn {
                    signOutButton
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $viewModel.isAuthPresented) {
            AuthView(viewModel: viewModel)
        }
    }

    // MARK: - Header
    private var topBar: some View {
        HStack {
            Text("Profile")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            Button("Done") {
                dismiss()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(TunnelTheme.inkPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
            .buttonStyle(.plain)
        }
    }

    // MARK: - 01 Operator Identity
    private var operatorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let user = viewModel.session {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(TunnelTheme.surfaceRecessed)
                            .frame(width: 48, height: 48)
                            .overlay(
                                Circle()
                                    .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                            )

                        Text(user.initials)
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        if isEditingName {
                            HStack(spacing: 8) {
                                TextField("Name", text: $editedName)
                                    .font(TunnelTypography.bodyMedium)
                                    .foregroundStyle(TunnelTheme.inkPrimary)
                                    .textFieldStyle(.plain)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .tunnelHairlineCard(cornerRadius: 8, background: TunnelTheme.surfaceRecessed)

                                Button("Save") {
                                    let targetName = editedName
                                    isEditingName = false
                                    Task { await viewModel.updateName(targetName) }
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(TunnelTheme.signal)
                                .buttonStyle(.plain)
                            }
                        } else {
                            HStack(spacing: 8) {
                                Text(user.displayName)
                                    .font(.headline.weight(.semibold))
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
                            .font(.caption)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }

                    Spacer()
                }

                Divider()
                    .overlay(TunnelTheme.hairline)

                HStack(spacing: 8) {
                    Circle()
                        .fill(TunnelTheme.aligned)
                        .frame(width: 6, height: 6)

                    Text(user.mode == .supabase ? "SUPABASE SYNC  •  KEYCHAIN" : "LOCAL KEYCHAIN  •  ACTIVE")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.aligned)
                }
            } else {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(TunnelTheme.surfaceRecessed)
                            .frame(width: 44, height: 44)
                        Image(systemName: "person")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Guest Mode")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                        Text("Sessions and notes stay on this device.")
                            .font(.caption)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }
                    Spacer()
                }

                Button {
                    viewModel.switchMode(.signIn)
                    viewModel.isAuthPresented = true
                } label: {
                    HStack {
                        Text("Sign In or Create Account")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .background(TunnelTheme.signal)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .tunnelHairlineCard()
    }

    // MARK: - 02 Preferences & Engine Status
    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SYSTEM & DEFAULTS")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 0) {
                HStack {
                    Text("Default Window")
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(TunnelDurationPreset.allCases) { preset in
                            let selected = viewModel.defaultWindow == preset
                            Button {
                                viewModel.defaultWindow = preset
                            } label: {
                                Text(preset.label)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(selected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(selected ? TunnelTheme.inkPrimary : TunnelTheme.surfaceRecessed)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)

                Divider()
                    .overlay(TunnelTheme.hairline)
                    .padding(.leading, 16)

                HStack {
                    Text("AI Intent Gate")
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    Spacer()

                    HStack(spacing: 6) {
                        Circle()
                            .fill(viewModel.isAIKeyConfigured ? TunnelTheme.aligned : TunnelTheme.inkTertiary)
                            .frame(width: 6, height: 6)
                        Text(viewModel.isAIKeyConfigured ? "GROQ LIVE" : "ON-DEVICE")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)

                Divider()
                    .overlay(TunnelTheme.hairline)
                    .padding(.leading, 16)

                Toggle(isOn: $viewModel.strictModePreferred) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Strict Focus Default")
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)
                        Text("Marks new sessions for accountability lock.")
                            .font(.caption)
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }
                }
                .tint(TunnelTheme.signal)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
            }
            .tunnelHairlineCard()
        }
    }

    // MARK: - 03 Compact Telemetry Strip
    private var telemetrySummaryRow: some View {
        HStack(spacing: 0) {
            metricCell(value: "\(sessions.count)", label: "SESSIONS")
            Divider().frame(height: 30).overlay(TunnelTheme.hairline)
            metricCell(value: "\(totalMinutes)m", label: "FOCUSED")
            Divider().frame(height: 30).overlay(TunnelTheme.hairline)
            metricCell(value: "\(totalCuts)", label: "FEED CUTS")
        }
        .padding(.vertical, 14)
        .tunnelHairlineCard()
    }

    private func metricCell(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkPrimary)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Sign Out
    private var signOutButton: some View {
        Button {
            showSignOutConfirm = true
        } label: {
            Text("Sign Out")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TunnelTheme.signal)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .tunnelHairlineCard(
                    cornerRadius: 12,
                    background: TunnelTheme.surface,
                    borderColor: TunnelTheme.signal.opacity(0.35)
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
    }
}
