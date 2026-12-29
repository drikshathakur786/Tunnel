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
        VStack(alignment: .leading, spacing: 0) {
            topBackRow
                .padding(.horizontal, 20)
                .padding(.top, 16)

            Spacer(minLength: 24)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    titleBlock
                    groupedCredentialsCard
                    feedbackBanner
                }
                .padding(.horizontal, 20)
            }

            Spacer(minLength: 16)

            VStack(spacing: 16) {
                submitButton
                modeSwitchFooter
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 26)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    // MARK: - Top Back Chevron
    private var topBackRow: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close authentication")

            Spacer()

            Text(viewModel.isCloudConfigured ? "SUPABASE" : "KEYCHAIN")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Title
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(viewModel.authMode == .signIn ? "Welcome back" : "Create account")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Text(
                viewModel.authMode == .signIn
                    ? "Sign in to restore your study notes vault."
                    : "Keep your study notes vault and focus patterns synced."
            )
            .font(TunnelTypography.body)
            .foregroundStyle(TunnelTheme.inkSecondary)
        }
    }

    // MARK: - Unified Hairline Input Card
    private var groupedCredentialsCard: some View {
        VStack(spacing: 0) {
            if viewModel.authMode == .signUp {
                VStack(alignment: .leading, spacing: 6) {
                    Text("NAME")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.inkTertiary)

                    TextField("Driksha Thakur", text: $viewModel.displayName)
                        .font(TunnelTypography.body)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .email }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                Divider()
                    .overlay(TunnelTheme.hairline)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("EMAIL")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                TextField("name@icloud.com", text: $viewModel.email)
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.emailAddress)
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider()
                .overlay(TunnelTheme.hairline)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("PASSWORD")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.inkTertiary)

                    Spacer()

                    if viewModel.authMode == .signIn {
                        Button("FORGOT?") {
                            viewModel.infoMessage = "Reset password via your Supabase project dashboard or create a new local profile."
                            viewModel.errorMessage = nil
                        }
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TunnelTheme.signal)
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    Group {
                        if showPassword {
                            TextField("Minimum 6 characters", text: $viewModel.password)
                        } else {
                            SecureField("Minimum 6 characters", text: $viewModel.password)
                        }
                    }
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkPrimary)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            if viewModel.authMode == .signUp {
                Divider()
                    .overlay(TunnelTheme.hairline)

                VStack(alignment: .leading, spacing: 6) {
                    Text("CONFIRM PASSWORD")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.inkTertiary)

                    SecureField("Re-enter password", text: $viewModel.confirmPassword)
                        .font(TunnelTypography.body)
                        .foregroundStyle(TunnelTheme.inkPrimary)
                        .textContentType(.newPassword)
                        .focused($focusedField, equals: .confirmPassword)
                        .submitLabel(.go)
                        .onSubmit {
                            Task { await viewModel.submit() }
                        }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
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
                cornerRadius: 12,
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
                cornerRadius: 12,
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
            Group {
                if viewModel.isSubmitting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(viewModel.authMode == .signIn ? "Sign In" : "Create Account")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(TunnelTheme.signal)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSubmitting)
    }

    // MARK: - Footer Link
    private var modeSwitchFooter: some View {
        HStack(spacing: 6) {
            Text(viewModel.authMode == .signIn ? "New to Tunnel?" : "Already have an account?")
                .font(.caption)
                .foregroundStyle(TunnelTheme.inkSecondary)

            Button(viewModel.authMode == .signIn ? "Create account" : "Sign in") {
                withAnimation(.easeInOut(duration: 0.16)) {
                    viewModel.switchMode(viewModel.authMode == .signIn ? .signUp : .signIn)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(TunnelTheme.signal)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }
}
