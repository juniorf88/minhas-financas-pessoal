import SwiftUI

// MARK: - Tema (verde vivo + grafite)

enum Theme {
    static let vividGreen = Color(red: 0.18, green: 0.80, blue: 0.44)   // #2ECC71-ish
    static let deepGreen = Color(red: 0.08, green: 0.33, blue: 0.18)    // #14532D
    static let graphite = Color(red: 0.13, green: 0.13, blue: 0.12)     // #22201D
    static let sand = Color(red: 0.97, green: 0.96, blue: 0.94)         // #F7F5EF

    static var mainGradient: LinearGradient {
        LinearGradient(colors: [deepGreen, vividGreen],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func categoryColor(_ category: String) -> Color {
        switch category {
        case "Mercado": return .green
        case "Transporte": return .blue
        case "Moradia": return .orange
        case "Saúde": return .teal
        case "Lazer": return .indigo
        case "Assinaturas": return .cyan
        case "Educação": return .mint
        case "Dívidas": return .red
        default: return .gray
        }
    }

    static func categoryIcon(_ category: String) -> String {
        switch category {
        case "Mercado": return "cart.fill"
        case "Transporte": return "car.fill"
        case "Moradia": return "house.fill"
        case "Saúde": return "heart.fill"
        case "Lazer": return "film.fill"
        case "Assinaturas": return "play.rectangle.fill"
        case "Educação": return "book.fill"
        case "Dívidas": return "creditcard.fill"
        default: return "tag.fill"
        }
    }
}

// MARK: - Formatação / ocultar valores

/// Formata em R$ respeitando o modo "ocultar valores".
func money(_ value: Double, hidden: Bool) -> String {
    if hidden { return "R$ ••••" }
    return value.formatted(.currency(code: "BRL").locale(Locale(identifier: "pt_BR")))
}

func percentText(_ value: Double) -> String {
    let sign = value > 0 ? "+" : ""
    return "\(sign)\(value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))%"
}

extension Date {
    var monthYearText: String {
        formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "pt_BR")))
            .capitalized
    }
    var shortText: String {
        formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "pt_BR")))
    }
}

// MARK: - Cálculos derivados

enum Calc {
    static func balance(of account: Account, transactions: [FinanceTransaction]) -> Double {
        var total = account.initialBalance
        for t in transactions {
            switch t.kind {
            case .receita where t.accountID == account.id:
                total += t.amount
            case .despesa where t.accountID == account.id:
                total -= t.amount
            case .transferencia:
                if t.accountID == account.id { total -= t.amount }
                if t.toAccountID == account.id { total += t.amount }
            default:
                break
            }
        }
        return total
    }

    static func entries(of account: Account, transactions: [FinanceTransaction]) -> Double {
        transactions.reduce(0) { sum, t in
            switch t.kind {
            case .receita where t.accountID == account.id: return sum + t.amount
            case .transferencia where t.toAccountID == account.id: return sum + t.amount
            default: return sum
            }
        }
    }

    static func exits(of account: Account, transactions: [FinanceTransaction]) -> Double {
        transactions.reduce(0) { sum, t in
            switch t.kind {
            case .despesa where t.accountID == account.id: return sum + t.amount
            case .transferencia where t.accountID == account.id: return sum + t.amount
            default: return sum
            }
        }
    }

    static func isSameMonth(_ date: Date, year: Int, month: Int) -> Bool {
        let c = Calendar.current.dateComponents([.year, .month], from: date)
        return c.year == year && c.month == month
    }

    static func expenses(transactions: [FinanceTransaction], year: Int, month: Int) -> [FinanceTransaction] {
        transactions.filter { $0.kind == .despesa && isSameMonth($0.date, year: year, month: month) }
    }

    static func isFixedPaid(_ bill: FixedBill, payments: [FixedPayment], year: Int, month: Int) -> Bool {
        payments.contains { $0.billID == bill.id && $0.year == year && $0.month == month }
    }

    /// Fatura atual: soma da parcela vigente de cada compra não quitada.
    static func currentInvoice(purchases: [CardPurchase]) -> Double {
        purchases.filter { !$0.isFinished }.reduce(0) { $0 + $1.installmentValue }
    }

    /// Total ainda comprometido no cartão (todas as parcelas restantes).
    static func cardCommitted(purchases: [CardPurchase]) -> Double {
        purchases.reduce(0) { $0 + Double($1.remainingInstallments) * $1.installmentValue }
    }

    /// Falta pagar no mês: fixas não pagas + fatura + parcelas de empréstimo ativas.
    static func pendingToPay(bills: [FixedBill], payments: [FixedPayment],
                             purchases: [CardPurchase], loans: [Loan],
                             year: Int, month: Int) -> Double {
        let fixed = bills
            .filter { !isFixedPaid($0, payments: payments, year: year, month: month) }
            .reduce(0) { $0 + $1.amount }
        let loanPart = loans.filter { !$0.isFinished }.reduce(0) { $0 + $1.installmentAmount }
        return fixed + currentInvoice(purchases: purchases) + loanPart
    }
}
