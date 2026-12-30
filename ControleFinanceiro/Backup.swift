import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Backup em JSON (exportar/importar)
//
// O arquivo de backup é um JSON com todos os dados do app. A exportação e
// a importação usam o seletor de documentos do sistema (Files), então dá
// para salvar/abrir direto no Google Drive e no OneDrive
// instalados no aparelho — sem SDK de terceiros e sem credenciais.

struct BackupData: Codable {
    var version: Int = 1
    var exportedAt: Date = Date()
    var userName: String = ""
    var accounts: [AccountDTO] = []
    var transactions: [TransactionDTO] = []
    var fixedBills: [FixedBillDTO] = []
    var fixedPayments: [FixedPaymentDTO] = []
    /// Legado: primeiro cartão, para versões antigas do app.
    var cardConfig: CardConfigDTO?
    /// Todos os cartões. Opcional para ler backup antigo.
    var cardConfigs: [CardConfigDTO]?
    var cardPurchases: [CardPurchaseDTO] = []
    /// Assinaturas do cartão. Opcional para ler backup antigo.
    var cardSubscriptions: [CardSubscriptionDTO]?
    var investments: [InvestmentDTO] = []
    var loans: [LoanDTO] = []

    struct AccountDTO: Codable {
        var id: UUID; var name: String; var typeRaw: String
        var initialBalance: Double; var isMain: Bool; var createdAt: Date
    }
    struct TransactionDTO: Codable {
        var id: UUID; var kindRaw: String; var desc: String; var amount: Double
        var category: String; var date: Date
        var accountID: UUID?; var toAccountID: UUID?; var sourceID: UUID?
    }
    struct FixedBillDTO: Codable {
        var id: UUID; var name: String; var category: String
        var amount: Double; var dueDay: Int; var accountID: UUID?; var createdAt: Date
    }
    struct FixedPaymentDTO: Codable {
        var id: UUID; var billID: UUID; var year: Int; var month: Int; var paidAt: Date
    }
    struct CardConfigDTO: Codable {
        var id: UUID; var name: String; var limit: Double
        var closingDay: Int; var dueDay: Int
        var hasClosingDay: Bool?
        var createdAt: Date?
        var formatRaw: String?
        var lastDigits: String?
        var brandRaw: String?
    }
    struct CardPurchaseDTO: Codable {
        var id: UUID; var desc: String; var totalAmount: Double
        var installments: Int; var paidInstallments: Int; var purchaseDate: Date
        var cardID: UUID?
        /// Cobrança de assinatura. Opcional para ler backup antigo.
        var subscriptionID: UUID?
        var subscriptionMonthKey: String?
    }
    struct CardSubscriptionDTO: Codable {
        var id: UUID; var name: String; var amount: Double
        var billingDay: Int; var category: String; var cardID: UUID?
        var isActive: Bool; var startDate: Date; var endDate: Date?
        var createdAt: Date; var lastGeneratedMonthKey: String
    }
    struct InvestmentDTO: Codable {
        var id: UUID; var ticker: String; var name: String; var typeRaw: String
        var quantity: Double; var averagePrice: Double; var currentPrice: Double
        var dayChangePercent: Double?; var lastQuoteAt: Date?
    }
    struct LoanDTO: Codable {
        var id: UUID; var name: String; var typeRaw: String
        var totalAmount: Double; var installmentAmount: Double
        var totalInstallments: Int; var paidInstallments: Int; var dueDay: Int
        var monthlyRatePercent: Double?; var startDate: Date?
    }
}

enum BackupService {
    @MainActor
    static func makeBackup(context: ModelContext, userName: String) throws -> Data {
        var backup = BackupData()
        backup.userName = userName
        backup.accounts = try context.fetch(FetchDescriptor<Account>()).map {
            .init(id: $0.id, name: $0.name, typeRaw: $0.typeRaw,
                  initialBalance: $0.initialBalance, isMain: $0.isMain, createdAt: $0.createdAt)
        }
        backup.transactions = try context.fetch(FetchDescriptor<FinanceTransaction>()).map {
            .init(id: $0.id, kindRaw: $0.kindRaw, desc: $0.desc, amount: $0.amount,
                  category: $0.category, date: $0.date, accountID: $0.accountID,
                  toAccountID: $0.toAccountID, sourceID: $0.sourceID)
        }
        backup.fixedBills = try context.fetch(FetchDescriptor<FixedBill>()).map {
            .init(id: $0.id, name: $0.name, category: $0.category, amount: $0.amount,
                  dueDay: $0.dueDay, accountID: $0.accountID, createdAt: $0.createdAt)
        }
        backup.fixedPayments = try context.fetch(FetchDescriptor<FixedPayment>()).map {
            .init(id: $0.id, billID: $0.billID, year: $0.year, month: $0.month, paidAt: $0.paidAt)
        }
        let cardDTOs = try context.fetch(FetchDescriptor<CardConfig>()).map {
            BackupData.CardConfigDTO(id: $0.id, name: $0.name, limit: $0.limit,
                                     closingDay: $0.closingDay, dueDay: $0.dueDay,
                                     hasClosingDay: $0.hasClosingDay,
                                     createdAt: $0.createdAt,
                                     formatRaw: $0.formatRaw,
                                     lastDigits: $0.lastDigits,
                                     brandRaw: $0.brandRaw)
        }
        backup.cardConfigs = cardDTOs
        backup.cardConfig = cardDTOs.first
        backup.cardPurchases = try context.fetch(FetchDescriptor<CardPurchase>()).map {
            .init(id: $0.id, desc: $0.desc, totalAmount: $0.totalAmount,
                  installments: $0.installments, paidInstallments: $0.paidInstallments,
                  purchaseDate: $0.purchaseDate, cardID: $0.cardID,
                  subscriptionID: $0.subscriptionID,
                  subscriptionMonthKey: $0.subscriptionMonthKey)
        }
        backup.cardSubscriptions = try context.fetch(FetchDescriptor<CardSubscription>()).map {
            .init(id: $0.id, name: $0.name, amount: $0.amount,
                  billingDay: $0.billingDay, category: $0.category,
                  cardID: $0.cardID, isActive: $0.isActive,
                  startDate: $0.startDate, endDate: $0.endDate,
                  createdAt: $0.createdAt,
                  lastGeneratedMonthKey: $0.lastGeneratedMonthKey)
        }
        backup.investments = try context.fetch(FetchDescriptor<Investment>()).map {
            .init(id: $0.id, ticker: $0.ticker, name: $0.name, typeRaw: $0.typeRaw,
                  quantity: $0.quantity, averagePrice: $0.averagePrice,
                  currentPrice: $0.currentPrice, dayChangePercent: $0.dayChangePercent,
                  lastQuoteAt: $0.lastQuoteAt)
        }
        backup.loans = try context.fetch(FetchDescriptor<Loan>()).map {
            .init(id: $0.id, name: $0.name, typeRaw: $0.typeRaw,
                  totalAmount: $0.totalAmount, installmentAmount: $0.installmentAmount,
                  totalInstallments: $0.totalInstallments,
                  paidInstallments: $0.paidInstallments, dueDay: $0.dueDay,
                  monthlyRatePercent: $0.monthlyRatePercent, startDate: $0.startDate)
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(backup)
    }

    /// Apaga TODOS os dados financeiros (contas, cartões,
    /// lançamentos, fixas, pagamentos, investimentos e dívidas).
    /// Login, PIN e preferências ficam fora do SwiftData e não
    /// são tocados.
    @MainActor
    static func deleteAll(context: ModelContext) throws {
        for item in try context.fetch(FetchDescriptor<Account>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<FinanceTransaction>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<FixedBill>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<FixedPayment>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<CardConfig>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<CardPurchase>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<CardSubscription>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Investment>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Loan>()) { context.delete(item) }
        try context.save()
    }

    /// Substitui TODOS os dados atuais pelos do backup.
    @MainActor
    static func restore(data: Data, context: ModelContext) throws -> BackupData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(BackupData.self, from: data)

        try deleteAll(context: context)

        // Recria preservando os IDs (relações por UUID continuam válidas)
        for dto in backup.accounts {
            let account = Account(name: dto.name,
                                  type: AccountType(rawValue: dto.typeRaw) ?? .corrente,
                                  initialBalance: dto.initialBalance, isMain: dto.isMain)
            account.id = dto.id
            account.createdAt = dto.createdAt
            context.insert(account)
        }
        for dto in backup.transactions {
            let t = FinanceTransaction(
                kind: TransactionKind(rawValue: dto.kindRaw) ?? .despesa,
                desc: dto.desc, amount: dto.amount, category: dto.category,
                date: dto.date, accountID: dto.accountID,
                toAccountID: dto.toAccountID, sourceID: dto.sourceID)
            t.id = dto.id
            context.insert(t)
        }
        for dto in backup.fixedBills {
            let bill = FixedBill(name: dto.name, category: dto.category,
                                 amount: dto.amount, dueDay: dto.dueDay,
                                 accountID: dto.accountID)
            bill.id = dto.id
            bill.createdAt = dto.createdAt
            context.insert(bill)
        }
        for dto in backup.fixedPayments {
            let payment = FixedPayment(billID: dto.billID, year: dto.year, month: dto.month)
            payment.id = dto.id
            payment.paidAt = dto.paidAt
            context.insert(payment)
        }
        // Backup novo traz todos; antigo, só o cardConfig legado.
        let cardDTOs = backup.cardConfigs ?? backup.cardConfig.map { [$0] } ?? []
        for dto in cardDTOs {
            let config = CardConfig(name: dto.name, limit: dto.limit,
                                    closingDay: dto.closingDay, dueDay: dto.dueDay,
                                    hasClosingDay: dto.hasClosingDay ?? true,
                                    format: CardFormat(rawValue: dto.formatRaw ?? "") ?? .fisico,
                                    lastDigits: dto.lastDigits ?? "",
                                    brand: CardBrand.fromStored(dto.brandRaw ?? ""))
            config.id = dto.id
            if let createdAt = dto.createdAt { config.createdAt = createdAt }
            context.insert(config)
        }
        for dto in backup.cardPurchases {
            let purchase = CardPurchase(desc: dto.desc, totalAmount: dto.totalAmount,
                                        installments: dto.installments,
                                        purchaseDate: dto.purchaseDate,
                                        cardID: dto.cardID,
                                        subscriptionID: dto.subscriptionID,
                                        subscriptionMonthKey: dto.subscriptionMonthKey ?? "")
            purchase.id = dto.id
            purchase.paidInstallments = dto.paidInstallments
            context.insert(purchase)
        }
        for dto in backup.cardSubscriptions ?? [] {
            let sub = CardSubscription(name: dto.name, amount: dto.amount,
                                       billingDay: dto.billingDay,
                                       category: dto.category,
                                       cardID: dto.cardID,
                                       isActive: dto.isActive,
                                       startDate: dto.startDate,
                                       endDate: dto.endDate)
            sub.id = dto.id
            sub.createdAt = dto.createdAt
            sub.lastGeneratedMonthKey = dto.lastGeneratedMonthKey
            context.insert(sub)
        }
        for dto in backup.investments {
            let investment = Investment(
                ticker: dto.ticker, name: dto.name,
                type: InvestmentType(rawValue: dto.typeRaw) ?? .outro,
                quantity: dto.quantity, averagePrice: dto.averagePrice,
                currentPrice: dto.currentPrice)
            investment.id = dto.id
            investment.dayChangePercent = dto.dayChangePercent
            investment.lastQuoteAt = dto.lastQuoteAt
            context.insert(investment)
        }
        for dto in backup.loans {
            let loan = Loan(name: dto.name,
                            type: LoanType(rawValue: dto.typeRaw) ?? .outro,
                            totalAmount: dto.totalAmount,
                            installmentAmount: dto.installmentAmount,
                            totalInstallments: dto.totalInstallments,
                            paidInstallments: dto.paidInstallments,
                            dueDay: dto.dueDay,
                            monthlyRatePercent: dto.monthlyRatePercent,
                            startDate: dto.startDate)
            loan.id = dto.id
            context.insert(loan)
        }
        try context.save()
        return backup
    }

    static var suggestedFileName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return "controle-financeiro-backup-\(formatter.string(from: Date())).json"
    }
}

/// Documento JSON para o fileExporter do sistema.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
