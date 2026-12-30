import SwiftUI

/// Marca do app: árvore do saldo sobre gradiente verde profundo →
/// grafite, com fio de verde vivo como único acento.
private struct BrandMark: View {
    var size: CGFloat = 96

    var body: some View {
        VStack(spacing: DS.space4) {
            Image(systemName: "tree.fill")
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Theme.mainGradient,
                            in: RoundedRectangle(cornerRadius: DS.radiusL,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
                )
                .elevation(.floating)
            Capsule()
                .fill(Theme.vividGreen)
                .frame(width: DS.space6, height: DS.space1)
        }
        .accessibilityHidden(true)
    }
}

/// Tela de boas-vindas (primeira abertura): pede o nome.
struct WelcomeView: View {
    @AppStorage("userName") private var userName = ""
    @State private var name = ""

    var body: some View {
        VStack(spacing: DS.space8) {
            Spacer(minLength: DS.space6)

            VStack(spacing: DS.space6) {
                BrandMark()
                VStack(spacing: DS.space3) {
                    Text("Controle Financeiro")
                        .font(DS.display)
                        .multilineTextAlignment(.center)
                    Text("Contas, cartão, despesas, investimentos e dívidas num lugar só.")
                        .font(DS.secondary)
                        .foregroundStyle(Theme.secondaryText)
                        .lineSpacing(DS.bodyLineSpacing)
                        .multilineTextAlignment(.center)
                }
            }

            VStack(spacing: DS.space4) {
                HStack(spacing: DS.space3) {
                    Image(systemName: "person.fill")
                        .font(DS.iconFont)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                    TextField("Como você quer ser chamado?", text: $name)
                        .font(DS.body)
                        #if os(iOS)
                        .textInputAutocapitalization(.words)
                        #endif
                        .submitLabel(.done)
                        .onSubmit(start)
                }
                .padding(.horizontal, DS.space4)
                .frame(minHeight: 56)
                .background(Theme.surfaceFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                        .strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline)
                )

                Button(action: start) {
                    Text("Começar")
                        .frame(maxWidth: .infinity, minHeight: DS.space12)
                }
                .primaryButton()
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Spacer(minLength: DS.space6)

            Label("Sem conta em servidor. Seus dados ficam neste aparelho.",
                  systemImage: "lock.fill")
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, DS.space6)
        .padding(.vertical, DS.space8)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
    }

    private func start() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        userName = trimmed
    }
}

/// Tela de login local: Face ID/Touch ID e/ou PIN.
struct LoginView: View {
    @AppStorage("userName") private var userName = ""
    @AppStorage("useBiometrics") private var useBiometrics = true
    var onUnlock: () -> Void

    @State private var pin = ""
    @State private var error: String?
    @State private var triedBiometrics = false

    private var biometry: String? {
        useBiometrics ? AppLock.biometryName : nil
    }

    var body: some View {
        VStack(spacing: DS.space8) {
            Spacer(minLength: DS.space6)

            VStack(spacing: DS.space6) {
                BrandMark(size: 80)
                VStack(spacing: DS.space3) {
                    Text(userName.isEmpty ? "Bem-vindo de volta" : "Olá, \(userName)")
                        .font(DS.display)
                        .multilineTextAlignment(.center)
                    Text("Desbloqueie para ver suas finanças.")
                        .font(DS.secondary)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }

            VStack(spacing: DS.space6) {
                if let biometry {
                    Button {
                        Task { await tryBiometrics() }
                    } label: {
                        Label("Usar \(biometry)",
                              systemImage: biometry == "Face ID" ? "faceid" : "touchid")
                            .frame(maxWidth: .infinity, minHeight: DS.space12)
                    }
                    .primaryButton()
                }

                if biometry != nil, AppLock.hasPIN {
                    HStack(spacing: DS.space4) {
                        hairline
                        Text("ou")
                            .font(DS.caption.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)
                        hairline
                    }
                    .accessibilityHidden(true)
                }

                if AppLock.hasPIN {
                    VStack(spacing: DS.space4) {
                        SecureField("PIN", text: $pin)
                            .font(DS.value)
                            .monospacedDigit()
                            .multilineTextAlignment(.center)
                            .frame(minHeight: 56)
                            .background(Theme.surfaceFill,
                                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                             style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous)
                                    .strokeBorder(error == nil
                                                  ? Theme.surfaceStroke
                                                  : Theme.dangerText,
                                                  lineWidth: error == nil
                                                  ? DS.hairline : DS.focusRing)
                            )
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                            .submitLabel(.go)
                            .onSubmit(verifyPIN)
                            .accessibilityLabel("PIN")
                        pinButton
                    }
                }

                if let error {
                    Text(error)
                        .font(DS.secondary.weight(.semibold))
                        .foregroundStyle(Theme.dangerText)
                        .multilineTextAlignment(.center)
                }
            }

            Spacer(minLength: DS.space6)

            Label("Trava local neste aparelho.", systemImage: "lock.fill")
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.horizontal, DS.space6)
        .padding(.vertical, DS.space8)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
        .task {
            if useBiometrics, AppLock.biometryName != nil, !triedBiometrics {
                triedBiometrics = true
                await tryBiometrics()
            }
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Theme.surfaceStroke)
            .frame(height: DS.hairline)
    }

    /// Com biometria, o PIN é o caminho secundário; sem biometria,
    /// ele vira a ação principal da tela.
    @ViewBuilder
    private var pinButton: some View {
        if biometry != nil {
            Button { verifyPIN() } label: {
                Text("Entrar com PIN")
                    .frame(maxWidth: .infinity, minHeight: DS.space12)
            }
            .secondaryButton()
            .disabled(pin.isEmpty)
        } else {
            Button { verifyPIN() } label: {
                Text("Entrar com PIN")
                    .frame(maxWidth: .infinity, minHeight: DS.space12)
            }
            .primaryButton()
            .disabled(pin.isEmpty)
        }
    }

    private func tryBiometrics() async {
        if await AppLock.authenticateWithBiometrics() {
            onUnlock()
        }
    }

    private func verifyPIN() {
        if AppLock.verifyPIN(pin) {
            pin = ""
            error = nil
            onUnlock()
        } else {
            error = "PIN incorreto. Tente de novo."
            pin = ""
        }
    }
}
