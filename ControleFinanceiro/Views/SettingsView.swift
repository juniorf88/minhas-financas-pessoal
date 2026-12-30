import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("userName") private var userName = ""
    @AppStorage("lockEnabled") private var lockEnabled = false
    @AppStorage("useBiometrics") private var useBiometrics = true
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("appearance") private var appearance = "system"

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

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Configurações") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    profileSection
                    appearanceSection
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
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .appBackground()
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
        .confirmationDialog("Substituir os dados atuais?",
                            isPresented: $showingImportConfirm,
                            titleVisibility: .visible) {
            Button("Substituir", role: .destructive) { importBackup() }
            Button("Cancelar", role: .cancel) { pendingImportData = nil }
        } message: {
            Text("Os dados atuais serão apagados e substituídos pelos do arquivo.")
        }
        .confirmationDialog("Excluir todos os dados?",
                            isPresented: $showingWipeConfirm,
                            titleVisibility: .visible) {
            Button("Excluir tudo", role: .destructive) { wipeAllData() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Apaga contas, cartões, lançamentos, contas fixas, investimentos e dívidas deste aparelho. Login, PIN e preferências continuam. Não há como desfazer — exporte um backup antes se quiser guardar.")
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
            #if os(macOS)
            .frame(minWidth: 760, minHeight: 640)
            #endif
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 620)
        #endif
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
            HStack(spacing: DS.space3) {
                Text("Nome").itemTitleStyle()
                Spacer(minLength: DS.space2)
                TextField("Seu nome", text: $userName)
                    .font(DS.body)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 220)
                    .accessibilityLabel("Seu nome")
            }
            .frame(minHeight: DS.space12)
            .padding(.vertical, DS.space2)
            Hairline()
            SettingsButtonRow(icon: "eye.fill",
                              title: "Ver tela de boas-vindas",
                              value: "Prévia") {
                showingWelcomePreview = true
            }
        }
    }

    private var appearanceSection: some View {
        SettingsSection(title: "Aparência") {
            SettingsRow(icon: "circle.lefthalf.filled", title: "Tema") {
                Picker("Tema", selection: $appearance) {
                    Text("Sistema").tag("system")
                    Text("Claro").tag("light")
                    Text("Escuro").tag("dark")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .tint(Theme.accentText)
            }
            Hairline()
            SettingsRow(icon: "eye.slash.fill", title: "Ocultar valores") {
                Toggle("Ocultar valores", isOn: $hideValues)
                    .labelsHidden()
                    .tint(Theme.accentText)
            }
        }
    }

    private var accessSection: some View {
        SettingsSection(title: "Acesso",
                        footer: "Trava local, sem conta em servidor.") {
            SettingsRow(icon: "lock.fill", title: "Trava ao sair") {
                Toggle("Trava ao sair", isOn: $lockEnabled)
                    .labelsHidden()
                    .tint(Theme.accentText)
            }
            if lockEnabled {
                if let biometry = AppLock.biometryName {
                    Hairline()
                    SettingsRow(icon: biometry == "Face ID" ? "faceid" : "touchid",
                                title: "Usar \(biometry)") {
                        Toggle("Usar \(biometry)", isOn: $useBiometrics)
                            .labelsHidden()
                            .tint(Theme.accentText)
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
                        subtitle: "Mínimo de 4 dígitos") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space4) {
                    VStack(spacing: 0) {
                        SecureFieldRow(label: "Novo PIN", text: $pin)
                        Hairline()
                        SecureFieldRow(label: "Repita o PIN", text: $confirmation)
                    }
                    .padding(.horizontal, DS.space6)
                    .glassCard()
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
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .appBackground()
        .safeAreaInset(edge: .bottom) {
            Button { save() } label: {
                Text("Salvar PIN")
                    .frame(maxWidth: .infinity, minHeight: DS.space12)
            }
            .primaryButton()
            .padding(.horizontal, DS.space6)
            .padding(.vertical, DS.space3)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 300)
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
                .padding(.horizontal, DS.space1)
            VStack(spacing: 0) { content() }
                .padding(.horizontal, DS.space6)
                .glassCard()
            if let footer {
                Text(footer)
                    .captionStyle()
                    .lineSpacing(DS.captionLineSpacing)
                    .padding(.horizontal, DS.space1)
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
                }
                if !destructive {
                    Image(systemName: "chevron.right")
                        .font(DS.iconFontS)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: DS.space12)
            .padding(.vertical, DS.space2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value.map { "\(title): \($0)" } ?? title)
    }
}

/// Tile de ícone: gradiente verde profundo → grafite, símbolo branco
/// semibold. Destrutivo usa vermelho discreto.
private struct IconTile: View {
    let icon: String
    var destructive: Bool = false

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(destructive ? Theme.dangerText : Color.white)
            .frame(width: 32, height: 32)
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

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            SecureField("••••", text: $text)
                .font(DS.value)
                .monospacedDigit()
                .accessibilityLabel(label)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space3)
    }
}

