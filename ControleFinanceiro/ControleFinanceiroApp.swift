import SwiftUI
import SwiftData

@main
struct ControleFinanceiroApp: App {
    @AppStorage("userName") private var userName = ""
    @AppStorage("lockEnabled") private var lockEnabled = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var isUnlocked = false

    private let container: ModelContainer

    init() {
        let schema = Schema([
            Account.self,
            FinanceTransaction.self,
            FixedBill.self,
            FixedPayment.self,
            CardConfig.self,
            CardPurchase.self,
            CardSubscription.self,
            Investment.self,
            Loan.self
        ])

        // SwiftData apenas local, sem iCloud/CloudKit: assim o app compila
        // e instala com conta Apple gratuita. Backup é por arquivo JSON
        // exportado/importado (Google Drive / OneDrive via Files).
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        guard let resolved = try? ModelContainer(for: schema, configurations: [config]) else {
            fatalError("Falha ao criar o banco de dados local.")
        }
        container = resolved
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if userName.trimmingCharacters(in: .whitespaces).isEmpty {
                    WelcomeView()
                } else if lockEnabled && !isUnlocked {
                    LoginView { isUnlocked = true }
                } else {
                    ContentView()
                }
            }
            .onChange(of: scenePhase) { _, phase in
                // Trava de novo ao sair do app
                if phase == .background {
                    isUnlocked = false
                }
            }
        }
        .modelContainer(container)
        #if os(macOS)
        .windowResizability(.contentMinSize)
        #endif
    }
}
