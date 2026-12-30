import Foundation
import SwiftData

// MARK: - Enums

enum AccountType: String, CaseIterable, Identifiable {
    case corrente = "Corrente"
    case poupanca = "Poupança"
    case dinheiro = "Dinheiro"
    var id: String { rawValue }
}

enum TransactionKind: String, CaseIterable, Identifiable {
    case receita = "Receita"
    case despesa = "Despesa"
    case transferencia = "Transferência"
    var id: String { rawValue }
}

enum InvestmentType: String, CaseIterable, Identifiable {
    case acao = "Ação"
    case fii = "FII"
    case rendaFixa = "Renda fixa"
    case tesouro = "Tesouro"
    case outro = "Outro"
    var id: String { rawValue }
    var usesTicker: Bool { self == .acao || self == .fii }
}

enum LoanType: String, CaseIterable, Identifiable {
    case consignado = "Consignado CLT"
    case pessoal = "Pessoal"
    case financiamento = "Financiamento"
    case outro = "Outro"
    var id: String { rawValue }
}

enum CardFormat: String, CaseIterable, Identifiable {
    case fisico = "Físico"
    case digital = "Digital"
    var id: String { rawValue }
    var icon: String { self == .fisico ? "creditcard.fill" : "iphone" }
}

enum CardBrand: String, CaseIterable, Identifiable {
    case visa = "Visa"
    case mastercard = "Mastercard"
    case elo = "Elo"
    case amex = "Amex"
    case outra = "Outra"
    var id: String { rawValue }

    var shortName: String { rawValue }

    /// Bandeira antiga removida das opções vira "Outra", sem quebrar.
    static func fromStored(_ raw: String) -> CardBrand? {
        if raw == "Hipercard" { return .outra }
        if raw == "American Express" { return .amex }
        return CardBrand(rawValue: raw)
    }
}

let expenseCategories = ["Mercado", "Transporte", "Moradia", "Saúde", "Lazer",
                         "Assinaturas", "Educação", "Dívidas", "Outros"]

// MARK: - Modelos SwiftData
// Valores monetários em Double (reais). Relações por UUID para manter o
// esquema simples e robusto entre plataformas.

@Model
final class Account {
    var id: UUID = UUID()
    var name: String = ""
    var typeRaw: String = AccountType.corrente.rawValue
    var initialBalance: Double = 0
    var isMain: Bool = false
    var createdAt: Date = Date()

    init(name: String, type: AccountType, initialBalance: Double, isMain: Bool = false) {
        self.id = UUID()
        self.name = name
        self.typeRaw = type.rawValue
        self.initialBalance = initialBalance
        self.isMain = isMain
        self.createdAt = Date()
    }

    var type: AccountType { AccountType(rawValue: typeRaw) ?? .corrente }
}

@Model
final class FinanceTransaction {
    var id: UUID = UUID()
    var kindRaw: String = TransactionKind.despesa.rawValue
    var desc: String = ""
    var amount: Double = 0
    var category: String = "Outros"
    var date: Date = Date()
    var accountID: UUID?
    var toAccountID: UUID?          // apenas para transferência
    var sourceID: UUID?             // ex.: pagamento de conta fixa que gerou o lançamento

    init(kind: TransactionKind, desc: String, amount: Double, category: String,
         date: Date = Date(), accountID: UUID? = nil, toAccountID: UUID? = nil,
         sourceID: UUID? = nil) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.desc = desc
        self.amount = amount
        self.category = category
        self.date = date
        self.accountID = accountID
        self.toAccountID = toAccountID
        self.sourceID = sourceID
    }

    var kind: TransactionKind { TransactionKind(rawValue: kindRaw) ?? .despesa }
}

@Model
final class FixedBill {
    var id: UUID = UUID()
    var name: String = ""
    var category: String = "Moradia"
    var amount: Double = 0
    var dueDay: Int = 10
    var accountID: UUID?
    var createdAt: Date = Date()

    init(name: String, category: String, amount: Double, dueDay: Int, accountID: UUID? = nil) {
        self.id = UUID()
        self.name = name
        self.category = category
        self.amount = amount
        self.dueDay = min(max(dueDay, 1), 31)
        self.accountID = accountID
        self.createdAt = Date()
    }
}

@Model
final class FixedPayment {
    var id: UUID = UUID()
    var billID: UUID = UUID()
    var year: Int = 2026
    var month: Int = 1
    var paidAt: Date = Date()

    init(billID: UUID, year: Int, month: Int) {
        self.id = UUID()
        self.billID = billID
        self.year = year
        self.month = month
        self.paidAt = Date()
    }
}

/// Cartão de crédito. Antes era configuração única; agora cada
/// registro é um cartão (vários por usuário). Campos novos têm
/// default para migração leve dos dados existentes: registros
/// antigos mantêm o dia de fechamento informado.
@Model
final class CardConfig {
    var id: UUID = UUID()
    var name: String = "Cartão"
    var limit: Double = 0
    var closingDay: Int = 17
    var dueDay: Int = 24
    /// Fechamento é opcional: nem sempre o usuário sabe o dia.
    var hasClosingDay: Bool = true
    var createdAt: Date = Date()
    /// Físico ou digital. Default para migração leve.
    var formatRaw: String = CardFormat.fisico.rawValue
    /// Só os 4 últimos dígitos, opcional. Nunca o número completo.
    var lastDigits: String = ""
    /// Bandeira opcional; vazio = não informada.
    var brandRaw: String = ""

    init(name: String, limit: Double, closingDay: Int, dueDay: Int,
         hasClosingDay: Bool = true,
         format: CardFormat = .fisico, lastDigits: String = "",
         brand: CardBrand? = nil) {
        self.id = UUID()
        self.name = name
        self.limit = limit
        self.closingDay = min(max(closingDay, 1), 31)
        self.dueDay = min(max(dueDay, 1), 31)
        self.hasClosingDay = hasClosingDay
        self.createdAt = Date()
        self.formatRaw = format.rawValue
        self.lastDigits = lastDigits
        self.brandRaw = brand?.rawValue ?? ""
    }

    var format: CardFormat { CardFormat(rawValue: formatRaw) ?? .fisico }
    var brand: CardBrand? { CardBrand.fromStored(brandRaw) }
}

@Model
final class CardPurchase {
    var id: UUID = UUID()
    var desc: String = ""
    var totalAmount: Double = 0
    var installments: Int = 1
    var paidInstallments: Int = 0
    var purchaseDate: Date = Date()
    /// Cartão da compra. Nil = compra antiga, de quando havia um
    /// cartão só; ela conta para o primeiro cartão cadastrado.
    var cardID: UUID?
    /// Assinatura que gerou esta cobrança. Nil = compra manual.
    /// Default para migração leve dos dados existentes.
    var subscriptionID: UUID?
    /// Mês da cobrança gerada ("2026-12"). Vazio em compra manual.
    /// Junto do subscriptionID, impede cobrança duplicada no mês.
    var subscriptionMonthKey: String = ""

    init(desc: String, totalAmount: Double, installments: Int,
         purchaseDate: Date = Date(), cardID: UUID? = nil,
         subscriptionID: UUID? = nil, subscriptionMonthKey: String = "") {
        self.id = UUID()
        self.desc = desc
        self.totalAmount = totalAmount
        self.installments = max(installments, 1)
        self.paidInstallments = 0
        self.purchaseDate = purchaseDate
        self.cardID = cardID
        self.subscriptionID = subscriptionID
        self.subscriptionMonthKey = subscriptionMonthKey
    }

    var isSubscriptionCharge: Bool { subscriptionID != nil }
    var installmentValue: Double {
        installments > 0 ? totalAmount / Double(installments) : totalAmount
    }
    var remainingInstallments: Int { max(installments - paidInstallments, 0) }
    var isFinished: Bool { remainingInstallments == 0 }
}

@Model
final class Investment {
    var id: UUID = UUID()
    var ticker: String = ""
    var name: String = ""
    var typeRaw: String = InvestmentType.acao.rawValue
    var quantity: Double = 0
    var averagePrice: Double = 0
    var currentPrice: Double = 0
    var dayChangePercent: Double?
    var lastQuoteAt: Date?

    init(ticker: String, name: String, type: InvestmentType, quantity: Double,
         averagePrice: Double, currentPrice: Double) {
        self.id = UUID()
        self.ticker = ticker
        self.name = name
        self.typeRaw = type.rawValue
        self.quantity = quantity
        self.averagePrice = averagePrice
        self.currentPrice = currentPrice
    }

    var type: InvestmentType { InvestmentType(rawValue: typeRaw) ?? .outro }
    var currentValue: Double { quantity * currentPrice }
    var investedValue: Double { quantity * averagePrice }
    var result: Double { currentValue - investedValue }
    var resultPercent: Double {
        investedValue != 0 ? result / investedValue * 100 : 0
    }
}

@Model
final class Loan {
    var id: UUID = UUID()
    var name: String = ""
    var typeRaw: String = LoanType.consignado.rawValue
    var totalAmount: Double = 0
    var installmentAmount: Double = 0
    var totalInstallments: Int = 1
    var paidInstallments: Int = 0
    var dueDay: Int = 10
    var monthlyRatePercent: Double?
    var startDate: Date?

    init(name: String, type: LoanType, totalAmount: Double, installmentAmount: Double,
         totalInstallments: Int, paidInstallments: Int, dueDay: Int,
         monthlyRatePercent: Double? = nil, startDate: Date? = nil) {
        self.id = UUID()
        self.name = name
        self.typeRaw = type.rawValue
        self.totalAmount = totalAmount
        self.installmentAmount = installmentAmount
        self.totalInstallments = max(totalInstallments, 1)
        self.paidInstallments = min(max(paidInstallments, 0), max(totalInstallments, 1))
        self.dueDay = min(max(dueDay, 1), 31)
        self.monthlyRatePercent = monthlyRatePercent
        self.startDate = startDate
    }

    var type: LoanType { LoanType(rawValue: typeRaw) ?? .outro }
    var remainingInstallments: Int { max(totalInstallments - paidInstallments, 0) }
    var remainingBalance: Double { Double(remainingInstallments) * installmentAmount }
    var paidPercent: Double {
        totalInstallments > 0 ? Double(paidInstallments) / Double(totalInstallments) * 100 : 0
    }
    var isFinished: Bool { remainingInstallments == 0 }

    /// Mês/ano estimado da última parcela, contando a partir do mês atual.
    var payoffDate: Date? {
        guard remainingInstallments > 0 else { return nil }
        let cal = Calendar.current
        let now = Date()
        guard let base = cal.date(from: cal.dateComponents([.year, .month], from: now)),
              let target = cal.date(byAdding: .month, value: remainingInstallments - 1, to: base)
        else { return nil }
        var comps = cal.dateComponents([.year, .month], from: target)
        comps.day = min(dueDay, 28)
        return cal.date(from: comps)
    }
}

/// Assinatura recorrente no cartão (Netflix, Spotify etc.):
/// cadastrada uma vez, gera a cobrança de cada mês na fatura
/// sem lançamento manual. Modelo novo no esquema — SwiftData
/// cria a tabela sem tocar nos dados existentes.
@Model
final class CardSubscription {
    var id: UUID = UUID()
    var name: String = ""
    var amount: Double = 0
    /// Dia da cobrança no cartão, 1–31 (mês curto usa o último dia).
    var billingDay: Int = 10
    var category: String = "Assinaturas"
    var cardID: UUID?
    /// Pausada não gera cobrança nova; as já geradas ficam.
    var isActive: Bool = true
    var startDate: Date = Date()
    /// Fim opcional: depois desta data, não gera mais.
    var endDate: Date?
    var createdAt: Date = Date()
    /// Último mês gerado ("2026-12"). Evita duplicar ao reabrir
    /// o app e respeita a exclusão manual da cobrança do mês:
    /// apagar a cobrança não faz ela voltar no mesmo mês.
    var lastGeneratedMonthKey: String = ""

    init(name: String, amount: Double, billingDay: Int,
         category: String = "Assinaturas", cardID: UUID?,
         isActive: Bool = true, startDate: Date = Date(),
         endDate: Date? = nil) {
        self.id = UUID()
        self.name = name
        self.amount = amount
        self.billingDay = min(max(billingDay, 1), 31)
        self.category = category
        self.cardID = cardID
        self.isActive = isActive
        self.startDate = startDate
        self.endDate = endDate
        self.createdAt = Date()
        self.lastGeneratedMonthKey = ""
    }

    /// Encerrada: fim definido e já passou.
    var isEnded: Bool {
        guard let endDate else { return false }
        return endDate < Calendar.current.startOfDay(for: Date())
    }
}
