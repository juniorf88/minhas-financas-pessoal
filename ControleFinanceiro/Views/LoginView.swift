import SwiftUI

/// Tela de boas-vindas (primeira abertura): pede o nome.
struct WelcomeView: View {
    @AppStorage("userName") private var userName = ""
    @State private var name = ""

    var body: some View {
        VStack(spacing: DS.spaceL) {
            Spacer()
            Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                .font(.system(size: 76))
                .foregroundStyle(Theme.mainGradient)
            VStack(spacing: 8) {
                Text("Controle Financeiro")
                    .font(.largeTitle.weight(.bold))
                Text("Suas contas, cartão, despesas, investimentos e dívidas num lugar só — neste aparelho, sem conta em servidor.")
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
            TextField("Como você quer ser chamado?", text: $name)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                #if os(iOS)
                .textInputAutocapitalization(.words)
                #endif
            Button {
                userName = name.trimmingCharacters(in: .whitespaces)
            } label: {
                Text("Começar")
                    .frame(maxWidth: .infinity)
                                }
            .primaryButton()
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            Spacer()
        }
        .padding(DS.spaceL)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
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

    var body: some View {
        VStack(spacing: DS.spaceL) {
            Spacer()
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.mainGradient)
            VStack(spacing: 6) {
                Text(userName.isEmpty ? "Bem-vindo de volta" : "Olá, \(userName)")
                    .screenTitleStyle()
                Text("Desbloqueie para ver suas finanças.")
                    .foregroundStyle(Theme.secondaryText)
            }

            if useBiometrics, let biometry = AppLock.biometryName {
                Button {
                    Task { await tryBiometrics() }
                } label: {
                    Label("Usar \(biometry)",
                          systemImage: biometry == "Face ID" ? "faceid" : "touchid")
                        .frame(maxWidth: .infinity)
                                        }
                .primaryButton()
            }

            if AppLock.hasPIN {
                VStack(spacing: 12) {
                    SecureField("PIN", text: $pin)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .onSubmit(verifyPIN)
                    Button("Entrar com PIN") { verifyPIN() }
                        .secondaryButton()
                        .disabled(pin.isEmpty)
                }
            }

            if let error {
                Text(error).foregroundStyle(Theme.dangerText).font(.subheadline)
            }

            Text("Trava local, sem conta em servidor.")
                .captionStyle()
            Spacer()
        }
        .padding(DS.spaceL)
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
