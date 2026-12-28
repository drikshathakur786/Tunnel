import SwiftUI
import TunnelKit

struct AuthView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: TunnelAuthViewModel

    @State private var showPassword = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case name, email, password, confirmPassword
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                topBar
                titleBlock
                modeSwitcher
                formFields
                feedbackBanner
                submitButton
                footerStatus
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    // MARK: - Top Instrument Header
    private var topBar: some View {
        HStack {
            HStack(spacing: 7) {
                Image(systemName: "scope")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TunnelTheme.signal)
                Text("TNL / AUTH")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(1.0)
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 32, height: 32)
                    .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close authentication")
        }
    }

    // MARK: - Title
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(viewModel.authMode == .signIn ? "Welcome back." : "Create operator ID.")
                .font(TunnelTypography.displayTitle)
                .foregroundStyle(TunnelTheme.inkPrimary)

            Text(
                viewModel.authMode == .signIn
                    ? "Sign in to sync your focus sessions, notes, and strict accountability rules."
                    : "Keep your study notes, patterns, and strict buddy key linked across installs."
            )
            .font(TunnelTypography.body)
            .foregroundStyle(TunnelTheme.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Mode Switcher
    private var modeSwitcher: some View {
        HStack(spacing: 6) {
            ForEach(TunnelAuthScreenMode.allCases) { mode in
                let selected = viewModel.authMode == mode
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.switchMode(mode)
                    }
                } label: {
                    Text(mode.rawValue.uppercased())
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(selected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(selected ? TunnelTheme.inkPrimary : TunnelTheme.surface)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(selected ? Color.clear : TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Form Fields
    private var formFields: some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.authMode == .signUp {
                indexedField(index: "01", label: "DISPLAY NAME", isFocused: focusedField == .name) {
                    TextField("Driksha Thakur", text: $viewModel.displayName)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .email }
                }
            }

            indexedField(
                index: viewModel.authMode == .signUp ? "02" : "01",
                label: "EMAIL ADDRESS",
                isFocused: focusedField == .email
            ) {
                TextField("you@example.com", text: $viewModel.email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.emailAddress)
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
            }

            indexedField(
                index: viewModel.authMode == .signUp ? "03" : "02",
                label: "PASSWORD",
                isFocused: focusedField == .password
            ) {
                HStack(spacing: 8) {
                    Group {
                        if showPassword {
                            TextField("Minimum 6 characters", text: $viewModel.password)
                        } else {
                            SecureField("Minimum 6 characters", text: $viewModel.password)
                        }
                    }
                    .textContentType(viewModel.authMode == .signIn ? .password : .newPassword)
                    .focused($focusedField, equals: .password)
                    .submitLabel(viewModel.authMode == .signUp ? .next : .go)
                    .onSubmit {
                        if viewModel.authMode == .signUp {
                            focusedField = .confirmPassword
                        } else {
                            Task { await viewModel.submit() }
                        }
                    }

                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if viewModel.authMode == .signUp {
                indexedField(index: "04", label: "CONFIRM PASSWORD", isFocused: focusedField == .confirmPassword) {
                    SecureField("Re-enter password", text: $viewModel.confirmPassword)
                        .textContentType(.newPassword)
                        .focused($focusedField, equals: .confirmPassword)
                        .submitLabel(.go)
                        .onSubmit {
                            Task { await viewModel.submit() }
                        }
                }
            }
        }
    }

    private func indexedField<Content: View>(
        index: String,
        label: String,
        isFocused: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("\(index)   \(label)")
                .font(TunnelTypography.telemetryMeta)
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            content()
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .tunnelHairlineCard(
                    cornerRadius: 12,
                    background: TunnelTheme.surface,
                    borderColor: isFocused ? TunnelTheme.inkSecondary : TunnelTheme.hairline
                )
        }
    }

    // MARK: - Inline Feedback
    @ViewBuilder
    private var feedbackBanner: some View {
        if let error = viewModel.errorMessage {
            HStack(spacing: 8) {
                Circle()
                    .fill(TunnelTheme.signal)
                    .frame(width: 6, height: 6)
                Text(error)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TunnelTheme.signal)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tunnelHairlineCard(
                cornerRadius: 10,
                background: TunnelTheme.signalTint,
                borderColor: TunnelTheme.signal.opacity(0.4)
            )
        } else if let info = viewModel.infoMessage {
            HStack(spacing: 8) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 6, height: 6)
                Text(info)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TunnelTheme.aligned)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tunnelHairlineCard(
                cornerRadius: 10,
                background: TunnelTheme.alignedTint,
                borderColor: TunnelTheme.aligned.opacity(0.4)
            )
        }
    }

    // MARK: - Primary CTA
    private var submitButton: some View {
        Button {
            focusedField = nil
            Task { await viewModel.submit() }
        } label: {
            HStack {
                Text(viewModel.authMode == .signIn ? "Sign In" : "Create Account")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if viewModel.isSubmitting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .background(TunnelTheme.signal)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSubmitting)
    }

    // MARK: - Auth Mode Telemetry
    private var footerStatus: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(viewModel.isCloudConfigured ? TunnelTheme.aligned : TunnelTheme.inkTertiary)
                .frame(width: 6, height: 6)

            Text(
                viewModel.isCloudConfigured
                    ? "SUPABASE CLOUD AUTH  •  KEYCHAIN"
                    : "LOCAL KEYCHAIN AUTH  •  OFFLINE READY"
            )
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .tracking(0.7)
            .foregroundStyle(TunnelTheme.inkTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 4)
    }
}
