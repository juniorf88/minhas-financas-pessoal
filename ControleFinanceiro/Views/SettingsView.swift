import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    /// true dentro do painel lateral do iPad/Mac: só as opções
    /// roláveis, sem cabeçalho nem fundo próprios — título,
    /// botão de fechar e `Theme.screenBackground` são do
    /// painel. false é o modo folha do iPhone, com cabeçalho
    /// e fechar próprios.
    var embedded = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("userName") private var userName = ""
    @AppStorage("lockEnabled") private var lockEnabled = false
    @AppStorage("useBiometrics") private var useBiometrics = true

    @State private var showingExport = false
    @State private var exportDocument: BackupDocument?
    @State private var showingImport = false
    @State private var pendingImportData: Data?
    @State private var showingImportConfirm = false
    @State private var message: String?
    @State private var showingPINSetup = false
    @State private var hasPIN = AppLock.hasPIN
    @State private var showingWipeConfirm = false
    @State private var showingWelcomePreview = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        Group {
            if embedded {
                embeddedBody
            } else {
                sheetBody
            }
        }
        .fileExporter(isPresented: $showingExport,
                      document: exportDocument,
                      contentType: .json,
                      defaultFilename: BackupService.suggestedFileName) { result in
            switch result {
            case .success:
                message = "Backup exportado."
            case .failure(let error):
                message = "Falha ao exportar: \(error.localizedDescription)"
            }
        }
        .fileImporter(isPresented: $showingImport,
                      allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    pendingImportData = data
                    showingImportConfirm = true
                } else {
                    message = "Falha na leitura do arquivo."
                }
            case .failure(let error):
                message = "Falha na importação: \(error.localizedDescription)"
            }
        }
        .sheet(isPresented: $showingImportConfirm) {
            ConfirmSheet(
                title: "Substituir os dados atuais?",
                message: "Os dados atuais serão apagados e substituídos pelos do arquivo.",
                confirmTitle: "Substituir",
                onConfirm: {
                    showingImportConfirm = false
                    importBackup()
                },
                onCancel: {
                    showingImportConfirm = false
                    pendingImportData = nil
                })
        }
        .sheet(isPresented: $showingWipeConfirm) {
            ConfirmSheet(
                title: "Excluir todos os dados?",
                message: "Apaga contas, cartões, lançamentos, contas fixas, investimentos e dívidas deste aparelho. Login, PIN e preferências continuam. Não há como desfazer — exporte um backup antes se quiser guardar.",
                confirmTitle: "Excluir tudo",
                onConfirm: {
                    showingWipeConfirm = false
                    wipeAllData()
                },
                onCancel: { showingWipeConfirm = false })
        }
        .sheet(isPresented: $showingPINSetup) {
            PINSetupView {
                hasPIN = AppLock.hasPIN
            }
        }
        .sheet(isPresented: $showingWelcomePreview) {
            // Prévia isolada: nome e foto digitados ali vivem só em
            // @State da WelcomeView e nunca gravam no cadastro real.
            WelcomeView(isPreview: true) {
                showingWelcomePreview = false
            }
            .sheetSurface()
            #if os(macOS)
            .frame(minWidth: 760, minHeight: 640)
            #endif
        }
        #if os(macOS)
        // Largura mínima só no modo folha: no painel lateral a
        // largura é a do painel, sem forçar tamanho de popup.
        .frame(minWidth: embedded ? 0 : 520,
               minHeight: embedded ? 0 : 620)
        #endif
    }

    /// Opções dentro do painel lateral, roláveis na largura do
    /// painel. Sem cabeçalho nem fundo: os dois são do painel.
    private var embeddedBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.space6) {
                sections
            }
            .padding(.horizontal, DS.space4)
            .padding(.top, DS.space4)
            .padding(.bottom, DS.space6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Modo folha do iPhone (sem `embedded`).
    private var sheetBody: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Configurações",
                        subtitle: "Perfil, acesso e dados neste aparelho.",
                        eyebrow: "Ajustes", icon: "gearshape.fill") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    sections
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space8)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
    }

    @ViewBuilder
    private var sections: some View {
        profileSection
        accessSection
        backupSection
        dataSection
        if let message {
            HStack(spacing: DS.space3) {
                Image(systemName: "checkmark.circle.fill")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(message)
                    .font(DS.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard()
        }
    }

    // MARK: - Seções

    private var profileSection: some View {
        SettingsSection(title: "Perfil") {
            HStack(spacing: DS.space4) {
                ProfileAvatarView(size: 64)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(userName.isEmpty ? "Perfil" : userName)
                        .font(DS.cardTitleStrong)
                        .lineLimit(1)
                    Text("Foto apenas neste aparelho.")
                        .captionStyle()
                }
                Spacer(minLength: DS.space2)
            }
            .padding(.vertical, DS.space4)
            Hairline()
            VStack(alignment: .leading, spacing: DS.space2) {
                Text("NOME")
                    .font(DS.chip)
                    .tracking(0.8)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField("Seu nome", text: $userName)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($nameFocused)
                    .accessibilityLabel("Seu nome")
                    .padding(.horizontal, DS.space4)
                    .frame(minHeight: DS.fieldHeight)
                    .background(Theme.surfaceFill,
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous)
                            .strokeBorder(nameFocused ? Theme.vividGreen
                                          : Theme.surfaceStroke,
                                          lineWidth: nameFocused ? DS.focusRing
                                          : DS.hairline)
                    )
                    .animation(.easeInOut(duration: 0.18), value: nameFocused)
            }
            .padding(.vertical, DS.space3)
            Hairline()
            SettingsButtonRow(icon: "eye.fill",
                              title: "Ver tela de boas-vindas",
                              value: "Prévia") {
                showingWelcomePreview = true
            }
        }
    }

    private var accessSection: some View {
        SettingsSection(title: "Acesso",
                        footer: "Trava local, sem conta em servidor.") {
            SettingsRow(icon: "lock.fill", title: "Trava ao sair") {
                Toggle("Trava ao sair", isOn: $lockEnabled)
                    .labelsHidden()
                    .tint(Theme.vividGreen)
            }
            if lockEnabled {
                if let biometry = AppLock.biometryName {
                    Hairline()
                    SettingsRow(icon: biometry == "Face ID" ? "faceid" : "touchid",
                                title: "Usar \(biometry)") {
                        Toggle("Usar \(biometry)", isOn: $useBiometrics)
                            .labelsHidden()
                            .tint(Theme.vividGreen)
                    }
                }
                Hairline()
                SettingsButtonRow(icon: "number.square.fill",
                                  title: "PIN",
                                  value: hasPIN ? "Alterar" : "Definir") {
                    showingPINSetup = true
                }
                if hasPIN {
                    Hairline()
                    SettingsButtonRow(icon: "trash.fill",
                                      title: "Remover PIN",
                                      destructive: true) {
                        AppLock.removePIN()
                        hasPIN = false
                    }
                }
            }
        }
    }

    private var backupSection: some View {
        SettingsSection(title: "Backup e restauração",
                        footer: "Salve e abra pelo seletor de arquivos: Google Drive e OneDrive inclusos.") {
            SettingsButtonRow(icon: "square.and.arrow.up",
                              title: "Exportar em JSON") {
                exportBackup()
            }
            Hairline()
            SettingsButtonRow(icon: "square.and.arrow.down",
                              title: "Importar arquivo") {
                showingImport = true
            }
        }
    }

    private var dataSection: some View {
        SettingsSection(title: "Dados",
                        footer: "Apaga só os dados financeiros. Login e preferências continuam.") {
            SettingsButtonRow(icon: "trash.fill",
                              title: "Excluir todos os dados",
                              destructive: true) {
                showingWipeConfirm = true
            }
        }
    }

    private func wipeAllData() {
        do {
            try BackupService.deleteAll(context: context)
            message = "Todos os dados foram excluídos."
        } catch {
            message = "Falha ao excluir: \(error.localizedDescription)"
        }
    }

    private func exportBackup() {
        do {
            let data = try BackupService.makeBackup(context: context, userName: userName)
            exportDocument = BackupDocument(data: data)
            showingExport = true
        } catch {
            message = "Falha ao gerar o backup: \(error.localizedDescription)"
        }
    }

    private func importBackup() {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            let backup = try BackupService.restore(data: data, context: context)
            if !backup.userName.isEmpty { userName = backup.userName }
            message = "Backup restaurado (exportado em \(backup.exportedAt.formatted(.dateTime.day().month().year().locale(Locale(identifier: "pt_BR")))))."
        } catch {
            message = "Arquivo inválido. Nada foi alterado. (\(error.localizedDescription))"
        }
    }
}

// MARK: - Definir PIN

struct PINSetupView: View {
    @Environment(\.dismiss) private var dismiss
    var onSave: () -> Void
    @State private var pin = ""
    @State private var confirmation = ""
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Definir PIN",
                        subtitle: "Mínimo de 4 dígitos",
                        eyebrow: "Acesso", icon: "lock.fill",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space4) {
                    VStack(spacing: DS.space3) {
                        SecureFieldRow(label: "Novo PIN", text: $pin)
                        SecureFieldRow(label: "Repita o PIN", text: $confirmation)
                    }
                    .appCard()
                    if let error {
                        Text(error)
                            .font(DS.secondary.weight(.semibold))
                            .foregroundStyle(Theme.dangerText)
                            .padding(.horizontal, DS.space1)
                    }
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        .safeAreaInset(edge: .bottom) {
            SheetFooter(primaryTitle: "Salvar PIN",
                        onCancel: { dismiss() },
                        onPrimary: { save() })
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 480)
        #endif
    }

    private func save() {
        guard pin.count >= 4, pin.allSatisfy(\.isNumber) else {
            error = "Use pelo menos 4 dígitos numéricos."
            return
        }
        guard pin == confirmation else {
            error = "Os PINs não conferem."
            return
        }
        AppLock.setPIN(pin)
        onSave()
        dismiss()
    }
}

// MARK: - Componentes locais da tela

/// Seção agrupada estilo iOS: rótulo pequeno, card de linhas com
/// hairlines e rodapé curto opcional.
private struct SettingsSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text(title.uppercased())
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            VStack(spacing: 0) { content() }
                .padding(.horizontal, DS.space6)
                .glassCard()
            if let footer {
                Text(footer)
                    .captionStyle()
                    .lineSpacing(DS.captionLineSpacing)
            }
        }
    }
}

/// Linha de configuração: ícone em tile, título e controle à direita.
private struct SettingsRow<Content: View>: View {
    let icon: String
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: DS.space3) {
            IconTile(icon: icon)
            Text(title)
                .itemTitleStyle()
                .lineLimit(1)
            Spacer(minLength: DS.space2)
            content()
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space2)
    }
}

/// Linha de ação: tile, título, valor discreto e chevron à direita.
private struct SettingsButtonRow: View {
    let icon: String
    let title: String
    var value: String? = nil
    var destructive: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.space3) {
                IconTile(icon: icon, destructive: destructive)
                Text(title)
                    .itemTitleStyle()
                    .foregroundStyle(destructive ? Theme.dangerText : Color.primary)
                    .lineLimit(1)
                Spacer(minLength: DS.space2)
                if let value {
                    Text(value)
                        .font(DS.secondary)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                // Coluna do chevron reservada também na linha
                // destrutiva: a borda direita alinha em todas.
                Group {
                    if !destructive {
                        Image(systemName: "chevron.right")
                            .font(DS.iconFontS)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .frame(width: DS.space4)
                .accessibilityHidden(true)
            }
            .frame(minHeight: DS.space12)
            .padding(.vertical, DS.space2)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(value.map { "\(title): \($0)" } ?? title)
    }
}

/// Tile de ícone: gradiente verde profundo → grafite, símbolo branco
/// semibold. Destrutivo usa vermelho vivo, só para exclusão.
private struct IconTile: View {
    let icon: String
    var destructive: Bool = false

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(destructive ? Theme.dangerText : Color.white)
            .frame(width: 36, height: 36)
            .background {
                if destructive {
                    RoundedRectangle(cornerRadius: DS.radiusS, style: .continuous)
                        .fill(Theme.dangerText.opacity(0.14))
                } else {
                    RoundedRectangle(cornerRadius: DS.radiusS, style: .continuous)
                        .fill(Theme.mainGradient)
                }
            }
            .accessibilityHidden(true)
    }
}

private struct SecureFieldRow: View {
    let label: String
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
            SecureField("••••", text: $text)
                .font(DS.value)
                .monospacedDigit()
                .textFieldStyle(.plain)
                .focused($focused)
                .accessibilityLabel(label)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .padding(.horizontal, DS.space4)
                .frame(minHeight: DS.fieldHeight)
                .background(Theme.surfaceFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusM,
                                     style: .continuous)
                        .strokeBorder(focused ? Theme.vividGreen
                                      : Theme.surfaceStroke,
                                      lineWidth: focused ? DS.focusRing
                                      : DS.hairline)
                )
                .animation(.easeInOut(duration: 0.18), value: focused)
        }
    }
}

