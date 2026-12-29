import SwiftUI
import SwiftData

struct OverviewView: View {
    @AppStorage("hideValues") private var hideValues = false
    @AppStorage("userName") private var userName = ""
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [FinanceTransaction]
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var purchases: [CardPurchase]
    @Query private var loans: [Loan]
    @Query private var cardConfigs: [CardConfig]

    @State private var monthOffset = 0
    @State private var showingCalendar = false
    @State private var showingTransfer = false
    @State private var showingReport = false

    private var displayedDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var year: Int { Calendar.current.component(.year, from: displayedDate) }
    private var month: Int { Calendar.current.component(.month, from: displayedDate) }
    private var mainAccount: Account? { accounts.first(where: \.isMain) ?? accounts.first }
    private var totalBalance: Double {
        accounts.reduce(0) { $0 + Calc.balance(of: $1, transactions: transactions) }
    }
    private var pendingPay: Double {
        Calc.pendingToPay(bills: bills, payments: payments, purchases: purchases,
                          loans: loans, year: year, month: month)
    }
    private var pendingReceive: Double {
        transactions
            .filter { $0.kind == .receita && Calc.isSameMonth($0.date, year: year, month: month) }
            .reduce(0) { $0 + $1.amount }
    }
    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 6..<12: return "Bom dia"
        case 12..<18: return "Boa tarde"
        default: return "Boa noite"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if accounts.isEmpty {
                    EmptyStateView(icon: "building.columns",
                                   title: "Comece cadastrando suas contas",
                                   message: "Na aba Contas, adicione suas contas e o saldo inicial de cada uma.")
                } else {
                    mainCard
                    otherAccounts
                }
                pendingsCard
                if showingCalendar {
                    MonthCalendarView(year: year, month: month)
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Visão geral")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingTransfer) { TransferFormView() }
        .sheet(isPresented: $showingReport) { MonthReportView(year: year, month: month) }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(userName.isEmpty ? greeting : "\(greeting), \(userName)")
                    .font(.title2.weight(.bold))
                Button {
                    withAnimation(.snappy) { showingCalendar.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                        Text(displayedDate.monthYearText)
                        Image(systemName: showingCalendar ? "chevron.up" : "chevron.down")
                            .font(.caption)
                    }
                    .font(.subheadline.weight(.medium))
                }
                .secondaryButton()
                .accessibilityLabel("Abrir calendário do mês")
            }
            Spacer()
            Text(String(userName.first ?? "J").uppercased())
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Theme.mainGradient, in: Circle())
        }
    }

    private var mainCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let main = mainAccount {
                HStack {
                    Label("\(main.name) · \(main.type.rawValue)", systemImage: "star.fill")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                    Spacer()
                    Text("Principal")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(.white.opacity(0.22), in: Capsule())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saldo da conta").font(.subheadline).opacity(0.85)
                    Text(money(Calc.balance(of: main, transactions: transactions), hidden: hideValues))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                }
                Divider().overlay(.white.opacity(0.35))
                HStack {
                    Text("Total em contas + carteira").font(.subheadline).opacity(0.9)
                    Spacer()
                    Text(money(totalBalance, hidden: hideValues)).fontWeight(.semibold)
                }
                GlassGroup(spacing: 12) {
                    HStack(spacing: 12) {
                        Button { showingTransfer = true } label: {
                            Label("Transferir", systemImage: "arrow.left.arrow.right")
                                .frame(maxWidth: .infinity)
                        }
                        .secondaryButton()
                        Button { showingReport = true } label: {
                            Label("Relatório", systemImage: "doc.text")
                                .frame(maxWidth: .infinity)
                        }
                        .secondaryButton()
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(Theme.mainGradient, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Theme.deepGreen.opacity(0.35), radius: 14, y: 6)
    }

    private var otherAccounts: some View {
        VStack(spacing: 0) {
            ForEach(accounts.filter { $0.id != mainAccount?.id }) { account in
                HStack {
                    Circle().fill(Theme.vividGreen).frame(width: 10, height: 10)
                    Text(account.name)
                    Spacer()
                    Text(money(Calc.balance(of: account, transactions: transactions), hidden: hideValues))
                        .fontWeight(.medium)
                }
                .padding(.vertical, 12)
                if account.id != accounts.filter({ $0.id != mainAccount?.id }).last?.id {
                    Divider()
                }
            }
        }
        .padding(.horizontal, 16)
        .glassCard()
    }

    private var pendingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Pendências do mês").font(.headline)
                Spacer()
                HStack(spacing: 10) {
                    Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                    Text(displayedDate.monthYearText).font(.subheadline.weight(.medium))
                    Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                    if monthOffset != 0 {
                        Button("Hoje") { monthOffset = 0 }.font(.subheadline)
                    }
                }
                .secondaryButton()
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Falta pagar", systemImage: "arrow.up.circle.fill")
                        .foregroundStyle(.red).font(.subheadline.weight(.medium))
                    Text(money(pendingPay, hidden: hideValues))
                        .font(.title3.weight(.bold))
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Label("Recebido no mês", systemImage: "arrow.down.circle.fill")
                        .foregroundStyle(Theme.deepGreen).font(.subheadline.weight(.medium))
                    Text(money(pendingReceive, hidden: hideValues))
                        .font(.title3.weight(.bold))
                }
                Spacer()
            }
            Text("Falta pagar soma contas fixas não pagas, fatura do cartão e parcelas de empréstimos.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(18)
        .glassCard()
    }
}

// MARK: - Calendário mensal com marcadores de vencimento

struct MonthCalendarView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Query private var bills: [FixedBill]
    @Query private var payments: [FixedPayment]
    @Query private var loans: [Loan]
    @Query private var cardConfigs: [CardConfig]

    let year: Int
    let month: Int
    @State private var selectedDay: Int?

    private var daysInMonth: Int {
        let cal = Calendar.current
        let comps = DateComponents(year: year, month: month, day: 1)
        guard let date = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: date) else { return 30 }
        return range.count
    }
    private var firstWeekdayOffset: Int {
        let cal = Calendar.current
        let comps = DateComponents(year: year, month: month, day: 1)
        guard let date = cal.date(from: comps) else { return 0 }
        return cal.component(.weekday, from: date) - 1 // domingo = 0
    }
    private var today: Int? {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return (c.year == year && c.month == month) ? c.day : nil
    }

    private func commitments(on day: Int) -> [String] {
        var items: [String] = []
        for bill in bills where min(bill.dueDay, daysInMonth) == day {
            let paid = Calc.isFixedPaid(bill, payments: payments, year: year, month: month)
            items.append("\(bill.name) — \(money(bill.amount, hidden: hideValues))\(paid ? " (pago)" : "")")
        }
        for loan in loans where !loan.isFinished && min(loan.dueDay, daysInMonth) == day {
            items.append("Parcela \(loan.name) — \(money(loan.installmentAmount, hidden: hideValues))")
        }
        if let card = cardConfigs.first {
            if min(card.closingDay, daysInMonth) == day {
                items.append("Fechamento da fatura (\(card.name))")
            }
            if min(card.dueDay, daysInMonth) == day {
                items.append("Vencimento da fatura (\(card.name))")
            }
        }
        return items
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Calendário").font(.headline)
            HStack {
                ForEach(Array(["D", "S", "T", "Q", "Q", "S", "S"].enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            let cells = Array(repeating: 0, count: firstWeekdayOffset) + Array(1...daysInMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if day == 0 {
                        Color.clear.frame(height: 40)
                    } else {
                        dayCell(day)
                    }
                }
            }
            if let selectedDay {
                let items = commitments(on: selectedDay)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Dia \(selectedDay)").font(.subheadline.weight(.semibold))
                    if items.isEmpty {
                        Text("Nenhum compromisso neste dia.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(items, id: \.self) { item in
                            Label(item, systemImage: "circle.fill")
                                .font(.subheadline)
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(18)
        .glassCard()
        .onAppear { selectedDay = today }
    }

    private func dayCell(_ day: Int) -> some View {
        let hasCommitment = !commitments(on: day).isEmpty
        let isToday = day == today
        let isSelected = day == selectedDay
        return Button {
            selectedDay = day
        } label: {
            VStack(spacing: 3) {
                Text("\(day)")
                    .font(.subheadline.weight(isToday || isSelected ? .bold : .regular))
                Circle()
                    .fill(hasCommitment ? Theme.vividGreen : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(
                isSelected ? Theme.vividGreen.opacity(0.22) :
                isToday ? Theme.vividGreen.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dia \(day)\(hasCommitment ? ", com compromissos" : "")")
    }
}
