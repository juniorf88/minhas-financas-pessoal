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

    var body: some View {
        NavigationStack {
            Form {
                Section("Perfil") {
                    HStack(spacing: 16) {
                        ProfileAvatarView(size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(userName.isEmpty ? "Perfil" : userName)
                                .itemTitleStyle()
                            Text("Foto apenas neste aparelho. Toque para trocar ou remover.")
                                .captionStyle()
                        }
                    }
                    .padding(.vertical, 4)
                    TextField("Seu nome", text: $userName)
                }

                Section("Aparência") {
                    Picker("Tema", selection: $appearance) {
                        Text("Sistema").tag("system")
                        Text("Claro").tag("light")
                        Text("Escuro").tag("dark")
                    }
                    Toggle("Ocultar valores", isOn: $hideValues)
                }

                Section {
                    Toggle("Trava ao sair", isOn: $lockEnabled)
                    if lockEnabled {
                        if let biometry = AppLock.biometryName {
                            Toggle("Usar \(biometry)", isOn: $useBiometrics)
                        }
                        Button(hasPIN ? "Alterar PIN" : "Definir PIN") {
                            showingPINSetup = true
                        }
                        if hasPIN {
                            Button("Remover PIN", role: .destructive) {
                                AppLock.removePIN()
                                hasPIN = false
                            }
                        }
                    }
                } header: {
                    Text("Acesso")
                } footer: {
                    Text("É uma trava deste aparelho (Face ID/Touch ID ou PIN guardado no Keychain). Não é conta em servidor — não há backend.")
                }

                Section {
                    Button {
                        exportBackup()
                    } label: {
                        Label("Exportar em JSON", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        showingImport = true
                    } label: {
                        Label("Importar arquivo", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Backup e restauração")
                } footer: {
                    Text("Exportar/importar usa o seletor de arquivos do sistema: dá para salvar e abrir direto no Google Drive e no OneDrive instalados. Os dados ficam só neste aparelho (sem iCloud/CloudKit) — exporte um backup de vez em quando.")
                }

                if let message {
                    Section { Text(message).font(.subheadline) }
                }
            }
            .navigationTitle("Configurações")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Concluir") { dismiss() }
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
            .confirmationDialog("Substituir os dados atuais?",
                                isPresented: $showingImportConfirm,
                                titleVisibility: .visible) {
                Button("Substituir", role: .destructive) { importBackup() }
                Button("Cancelar", role: .cancel) { pendingImportData = nil }
            } message: {
                Text("Os dados atuais serão apagados e substituídos pelos do arquivo.")
            }
            .sheet(isPresented: $showingPINSetup) {
                PINSetupView {
                    hasPIN = AppLock.hasPIN
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 620)
        #endif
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

struct PINSetupView: View {
    @Environment(\.dismiss) private var dismiss
    var onSave: () -> Void
    @State private var pin = ""
    @State private var confirmation = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                SecureField("Novo PIN (mínimo 4 dígitos)", text: $pin)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                SecureField("Repita o PIN", text: $confirmation)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                if let error {
                    Text(error).foregroundStyle(Theme.dangerText).font(.subheadline)
                }
            }
            .navigationTitle("Definir PIN")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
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
            }
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 300)
        #endif
    }
}
