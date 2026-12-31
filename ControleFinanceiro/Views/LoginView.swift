import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Entrada do app (boas-vindas e login)
//
// Mesmo sistema da Visão geral: hero em gradiente verde profundo →
// grafite com a árvore do saldo, card sólido de formulário, escala
// 4/8, raios e tipografia do DS. A composição se adapta ao espaço,
// não à plataforma: iPhone empilha hero e card; iPad e Mac em janela
// larga colocam os dois lado a lado, centrados e com largura máxima.
// Janela estreita (Split View, Mac redimensionado) volta a empilhar.
// A lógica de autenticação não mora aqui: só apresentação.

/// Casca compartilhada das telas de entrada.
private struct EntryShell<Content: View>: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let footerText: String
    @ViewBuilder var content: () -> Content

    @AppStorage("appearance") private var appearance = "system"
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { geometry in
            // Lado a lado só com largura e altura de sobra; fonte de
            // acessibilidade empilha para o texto nunca truncar.
            let wide = geometry.size.width >= 920
                && geometry.size.height >= 640
                && dynamicTypeSize < .accessibility1
            let compact = geometry.size.width < 430
            let verticalPadding = wide ? DS.space8 : DS.space6

            ScrollView {
                VStack(spacing: DS.space4) {
                    composition(wide: wide, compact: compact)
                    footer
                }
                .frame(maxWidth: wide ? 960 : 560)
                .frame(maxWidth: .infinity,
                       minHeight: max(geometry.size.height
                                      - verticalPadding * 2, 0),
                       alignment: .center)
                .padding(.horizontal, wide ? DS.space8 : DS.space4)
                .padding(.vertical, verticalPadding)
            }
            .scrollIndicators(.hidden)
        }
        .appBackground()
        .overlay(alignment: .topTrailing) {
            ThemeToggleButton()
                .padding(DS.space4)
        }
        .tint(Theme.accentText)
        .preferredColorScheme(appearance == "dark" ? .dark
                              : appearance == "light" ? .light : nil)
    }

    @ViewBuilder
    private func composition(wide: Bool, compact: Bool) -> some View {
        if wide {
            HStack(alignment: .center, spacing: DS.space4) {
                EntryHero(eyebrow: eyebrow, title: title,
                          subtitle: subtitle, wide: true, compact: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                formCard(wide: true)
                    .frame(width: 400)
                    .frame(maxHeight: .infinity)
            }
            .frame(height: 520)
        } else {
            VStack(spacing: DS.space4) {
                EntryHero(eyebrow: eyebrow, title: title,
                          subtitle: subtitle, wide: false, compact: compact)
                formCard(wide: false)
            }
        }
    }

    private func formCard(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            content()
            if wide {
                Spacer(minLength: 0)
            }
        }
        .padding(DS.cardPadding)
        .frame(maxWidth: .infinity,
               maxHeight: wide ? .infinity : nil,
               alignment: .topLeading)
        .glassCard()
    }

    private var footer: some View {
        Label(footerText, systemImage: "lock.fill")
            .font(DS.caption)
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}

/// Hero de entrada no espírito do hero da Visão geral: gradiente,
/// marca com árvore, título dominante e árvore do saldo com brilho.
private struct EntryHero: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let wide: Bool
    let compact: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "1.1"
    }

    var body: some View {
        Group {
            if wide {
                VStack(alignment: .leading, spacing: DS.space6) {
                    brandRow
                    Spacer(minLength: 0)
                    tree(size: 224)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    texts
                }
            } else {
                VStack(alignment: .leading, spacing: DS.space6) {
                    brandRow
                    if dynamicTypeSize >= .accessibility1 {
                        texts
                    } else {
                        HStack(alignment: .center, spacing: DS.space4) {
                            texts
                                .frame(maxWidth: .infinity, alignment: .leading)
                            tree(size: compact ? 80 : 112)
                        }
                    }
                }
            }
        }
        .padding(DS.space6)
        .frame(maxWidth: .infinity,
               maxHeight: wide ? .infinity : nil,
               alignment: .topLeading)
        .background(Theme.mainGradient,
                    in: RoundedRectangle(cornerRadius: DS.cardRadius,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 20, y: DS.space2)
    }

    /// Marca completa quando cabe; em tela estreita, nome em duas
    /// linhas e versão na legenda, sem truncar nada.
    private var brandRow: some View {
        ViewThatFits(in: .horizontal) {
            brandRowFull
            HStack(spacing: DS.space3) {
                brandTile
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("Controle")
                        .font(DS.cardTitleStrong)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("Financeiro · Versão \(appVersion)")
                        .font(DS.caption)
                        .foregroundStyle(Color.white.opacity(0.72))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var brandTile: some View {
        Image(systemName: "tree.fill")
            .font(DS.iconFontXL)
            .foregroundStyle(.white)
            .frame(width: DS.space12, height: DS.space12)
            .background(Color.white.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM,
                                 style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18),
                                  lineWidth: DS.hairline)
            )
            .accessibilityHidden(true)
    }

    private var brandRowFull: some View {
        HStack(spacing: DS.space3) {
            brandTile
            VStack(alignment: .leading, spacing: DS.space1) {
                Text("Finanças")
                    .font(DS.cardTitleStrong)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("Controle pessoal")
                    .font(DS.caption)
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            HStack(spacing: DS.space2) {
                Circle()
                    .fill(Theme.vividGreen)
                    .frame(width: DS.space2, height: DS.space2)
                    .accessibilityHidden(true)
                Text("Versão \(appVersion)")
                    .font(DS.chip)
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, DS.space3)
            .frame(minHeight: DS.space8)
            .background(Color.white.opacity(0.10), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16),
                                            lineWidth: DS.hairline))
            .accessibilityLabel("Versão \(appVersion)")
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text(eyebrow)
                .font(DS.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.vividGreen)
                .lineLimit(1)
            Text(title)
                .font(wide ? DS.display : DS.screenTitle)
                .foregroundStyle(.white)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(DS.secondary)
                .foregroundStyle(Color.white.opacity(0.78))
                .lineSpacing(DS.bodyLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tree(size: CGFloat) -> some View {
        // Árvore cheia realista, mesma imagem do card principal.
        Image("TreeHealthy")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: DS.cardRadius,
                                        style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.cardRadius,
                                 style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14),
                                  lineWidth: DS.hairline))
            .shadow(color: Color.black.opacity(0.25), radius: 16, y: 6)
            .accessibilityHidden(true)
    }
}

/// Campo de entrada no padrão dos formulários do app: rótulo discreto,
/// superfície sólida, anel de foco verde e borda de erro clara.
private struct EntryField<Content: View>: View {
    let label: String
    let systemImage: String
    var isFocused: Bool = false
    var isError: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            HStack(spacing: DS.space3) {
                Image(systemName: systemImage)
                    .font(DS.iconFont)
                    .foregroundStyle(isError ? Theme.dangerText
                                     : Theme.accentText)
                    .accessibilityHidden(true)
                content()
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(isError ? Theme.dangerText
                                  : isFocused ? Theme.vividGreen
                                  : Theme.surfaceStroke,
                                  lineWidth: isError || isFocused
                                  ? DS.focusRing : DS.hairline)
            )
        }
    }
}

/// Aviso de erro do login: ícone, texto curto e superfície própria.
private struct EntryErrorBanner: View {
    let text: String

    var body: some View {
        HStack(alignment: .center, spacing: DS.space3) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(DS.iconFont)
                .foregroundStyle(Theme.dangerText)
                .accessibilityHidden(true)
            Text(text)
                .font(DS.secondary.weight(.semibold))
                .foregroundStyle(Theme.dangerText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DS.space4)
        .padding(.vertical, DS.space3)
        .frame(maxWidth: .infinity, minHeight: DS.space12,
               alignment: .leading)
        .background(Theme.dangerText.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                .strokeBorder(Theme.dangerText.opacity(0.28),
                              lineWidth: DS.hairline)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Tela de boas-vindas (primeira abertura): pede nome e foto opcional.
///
/// Em modo prévia (`isPreview`), nome e foto vivem só em `@State`:
/// nada grava em `userName`/`avatarPhotoData`, e fechar volta ao app
/// exatamente como estava. Fora da prévia, grava apenas ao tocar em
/// Começar — a foto escolhida antes disso também é só estado local.
struct WelcomeView: View {
    var isPreview = false
    var onClose: (() -> Void)? = nil

    @AppStorage("userName") private var userName = ""
    @AppStorage("avatarPhotoData") private var avatarPhotoData: Data?
    @State private var name = ""
    @State private var photoData: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingPhotoPicker = false
    @State private var showingFileImporter = false
    @FocusState private var nameFocused: Bool

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        EntryShell(
            eyebrow: isPreview ? "Prévia · Boas-vindas" : "Boas-vindas",
            title: "Suas finanças em um só lugar",
            subtitle: "Contas, cartões, despesas, investimentos e dívidas com clareza.",
            footerText: isPreview
                ? "Prévia: nome, foto, PIN e dados continuam como estão."
                : "Sem conta em servidor. Seus dados ficam neste aparelho."
        ) {
            if isPreview {
                previewBanner
            }

            CardHeader(title: "Seu perfil",
                       icon: "person.fill",
                       subtitle: "Nome na saudação. Foto opcional.")

            photoRow

            EntryField(label: "Nome", systemImage: "person.fill",
                       isFocused: nameFocused) {
                TextField("Como quer ser chamado?", text: $name)
                    .textFieldStyle(.plain)
                    .font(DS.body)
                    #if os(iOS)
                    .textInputAutocapitalization(.words)
                    #endif
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .onSubmit(start)
                    .accessibilityLabel("Nome")
            }

            Button(action: start) {
                Text(isPreview ? "Fechar prévia" : "Começar")
                    .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
            }
            .primaryButton()
            .disabled(!isPreview && trimmedName.isEmpty)

            if isPreview {
                Button { onClose?() } label: {
                    Text("Voltar sem alterar nada")
                        .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
                }
                .secondaryButton()
            }

            Label(isPreview
                  ? "Preencha à vontade: nada desta tela é salvo."
                  : "A trava de entrada fica em Configurações.",
                  systemImage: isPreview ? "eye.fill" : "lock.fill")
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .photosPicker(isPresented: $showingPhotoPicker,
                      selection: $pickerItem, matching: .images)
        .fileImporter(isPresented: $showingFileImporter,
                      allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    photoData = ProfilePhoto.resizedJPEG(from: data)
                }
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    photoData = ProfilePhoto.resizedJPEG(from: data)
                }
            }
        }
    }

    /// Aviso de prévia com fechamento visível, sem depender de gesto.
    private var previewBanner: some View {
        HStack(alignment: .center, spacing: DS.space3) {
            Image(systemName: "eye.fill")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text("Prévia do primeiro acesso")
                    .font(DS.secondary.weight(.semibold))
                Text("É só para ver a tela. Nada será alterado.")
                    .font(DS.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: DS.space2)
            Button { onClose?() } label: {
                Image(systemName: "xmark")
                    .font(DS.iconFontS.weight(.semibold))
                    .frame(width: DS.space8, height: DS.space8)
                    .background(Theme.surfaceFill, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.surfaceStroke,
                                                   lineWidth: DS.hairline))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Fechar prévia")
        }
        .padding(.horizontal, DS.space4)
        .padding(.vertical, DS.space3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentText.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                .strokeBorder(Theme.accentText.opacity(0.28),
                              lineWidth: DS.hairline)
        )
    }

    /// Foto opcional: escolha local, salva só no Começar real.
    private var photoRow: some View {
        HStack(spacing: DS.space4) {
            photoPreview
            VStack(alignment: .leading, spacing: DS.space2) {
                Text("Foto do perfil")
                    .font(DS.itemTitle)
                Text(photoData == nil
                     ? "Opcional. Fica neste aparelho."
                     : "Foto escolhida. Toque para trocar.")
                    .font(DS.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Menu {
                    Button {
                        showingPhotoPicker = true
                    } label: {
                        Label("Escolher foto",
                              systemImage: "photo.on.rectangle")
                    }
                    Button {
                        showingFileImporter = true
                    } label: {
                        Label("Escolher arquivo", systemImage: "folder")
                    }
                    if photoData != nil {
                        Button(role: .destructive) {
                            photoData = nil
                        } label: {
                            Label("Remover foto", systemImage: "trash")
                        }
                    }
                } label: {
                    Label(photoData == nil ? "Adicionar foto" : "Trocar foto",
                          systemImage: "camera.fill")
                        .font(DS.secondary.weight(.semibold))
                        .foregroundStyle(Theme.accentText)
                        .padding(.horizontal, DS.space3)
                        .frame(minHeight: DS.space8)
                        .background(Theme.surfaceFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(
                            Theme.surfaceStroke, lineWidth: DS.hairline))
                }
                .accessibilityLabel(photoData == nil
                                    ? "Adicionar foto do perfil"
                                    : "Trocar ou remover foto do perfil")
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var photoPreview: some View {
        if let photoData, let image = ProfilePhoto.image(from: photoData) {
            image
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(
                    Theme.accentText.opacity(0.6), lineWidth: DS.focusRing))
                .accessibilityHidden(true)
        } else {
            ZStack(alignment: .bottomTrailing) {
                Text(String(trimmedName.first ?? "J").uppercased())
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(Theme.mainGradient, in: Circle())
                Image(systemName: "camera.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(DS.space2)
                    .background(Theme.deepGreen, in: Circle())
                    .overlay(Circle().strokeBorder(
                        Color.white.opacity(0.7), lineWidth: DS.hairline))
                    .offset(x: 2, y: 2)
            }
            .accessibilityHidden(true)
        }
    }

    private func start() {
        if isPreview {
            onClose?()
            return
        }
        guard !trimmedName.isEmpty else { return }
        if let photoData {
            avatarPhotoData = photoData
        }
        userName = trimmedName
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
    @FocusState private var pinFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var biometry: String? {
        useBiometrics ? AppLock.biometryName : nil
    }

    var body: some View {
        EntryShell(
            eyebrow: "Acesso local",
            title: userName.isEmpty ? "Bem-vindo de volta" : "Olá, \(userName)",
            subtitle: "Desbloqueie para ver suas finanças.",
            footerText: "Trava local neste aparelho."
        ) {
            CardHeader(title: "Desbloquear",
                       icon: "lock.fill",
                       subtitle: "Protegido neste aparelho.")

            if let biometry {
                Button {
                    Task { await tryBiometrics(manual: true) }
                } label: {
                    Label("Usar \(biometry)",
                          systemImage: biometry == "Face ID"
                          ? "faceid" : "touchid")
                        .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
                }
                .primaryButton()
            }

            if biometry != nil, AppLock.hasPIN {
                HStack(spacing: DS.space4) {
                    Hairline()
                    Text("ou")
                        .font(DS.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Hairline()
                }
                .accessibilityHidden(true)
            }

            if AppLock.hasPIN {
                VStack(alignment: .leading, spacing: DS.space4) {
                    EntryField(label: "PIN", systemImage: "number",
                               isFocused: pinFocused,
                               isError: error != nil) {
                        SecureField("Digite o PIN", text: $pin)
                            .textFieldStyle(.plain)
                            .font(DS.value)
                            .monospacedDigit()
                            .tracking(DS.space1)
                            .multilineTextAlignment(.center)
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                            .submitLabel(.go)
                            .focused($pinFocused)
                            .onSubmit(verifyPIN)
                            .accessibilityLabel("PIN")
                    }
                    pinButton
                }
            }

            // Área reservada: erro e ajuda ocupam o mesmo espaço,
            // sem o card mudar de tamanho ao falhar o PIN.
            ZStack(alignment: .leading) {
                if let error {
                    EntryErrorBanner(text: error)
                } else if biometry == nil && !AppLock.hasPIN {
                    EntryErrorBanner(
                        text: "Nenhum método de desbloqueio disponível neste aparelho.")
                } else {
                    Label("Seus dados continuam neste aparelho.",
                          systemImage: "lock.fill")
                        .font(DS.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: DS.space12,
                   alignment: .leading)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2),
                       value: error)
        }
        .task {
            if useBiometrics, AppLock.biometryName != nil, !triedBiometrics {
                triedBiometrics = true
                await tryBiometrics(manual: false)
            }
        }
    }

    /// Com biometria, o PIN é o caminho secundário; sem biometria,
    /// ele vira a ação principal da tela.
    @ViewBuilder
    private var pinButton: some View {
        if biometry != nil {
            Button { verifyPIN() } label: {
                Text("Entrar com PIN")
                    .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
            }
            .secondaryButton()
            .disabled(pin.isEmpty)
        } else {
            Button { verifyPIN() } label: {
                Text("Entrar com PIN")
                    .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
            }
            .primaryButton()
            .disabled(pin.isEmpty)
        }
    }

    private func tryBiometrics(manual: Bool) async {
        if await AppLock.authenticateWithBiometrics() {
            error = nil
            onUnlock()
        } else if manual {
            // A tentativa automática falha em silêncio (cancelamento
            // não é erro); o toque explícito merece resposta clara.
            error = AppLock.hasPIN
                ? "Não foi possível usar \(biometry ?? "a biometria"). Use o PIN ou tente de novo."
                : "Não foi possível usar \(biometry ?? "a biometria"). Tente de novo."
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
