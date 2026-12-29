import SwiftUI
import SwiftData
import Charts

struct InvestmentsView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \Investment.ticker) private var investments: [Investment]
    @State private var showingNew = false
    @State private var editing: Investment?
    @State private var isRefreshing = false
    @State private var refreshMessage: String?

    private var totalValue: Double { investments.reduce(0) { $0 + $1.currentValue } }
    private var totalInvested: Double { investments.reduce(0) { $0 + $1.investedValue } }
    private var totalResult: Double { totalValue - totalInvested }
    private var totalResultPercent: Double {
        totalInvested != 0 ? totalResult / totalInvested * 100 : 0
    }
    private var lastUpdate: Date? {
        investments.compactMap(\.lastQuoteAt).max()
    }
    private var byType: [(type: String, total: Double)] {
        Dictionary(grouping: investments, by: \.typeRaw)
            .map { (type: $0.key, total: $0.value.reduce(0) { $0 + $1.currentValue }) }
            .filter { $0.total > 0 }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Investimentos").font(.title2.weight(.bold))
                        Text("Cotações via Yahoo Finance")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { showingNew = true } label: {
                        Label("Novo ativo", systemImage: "plus")
                    }
                    .primaryButton()
                }

                if investments.isEmpty {
                    EmptyStateView(icon: "chart.line.uptrend.xyaxis",
                                   title: "Carteira vazia",
                                   message: "Cadastre ações, FIIs, renda fixa ou Tesouro. Ações e FIIs puxam o preço do Yahoo Finance.")
                } else {
                    summaryCard
                    HStack {
                        if let lastUpdate {
                            Text("Atualizado \(lastUpdate.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "pt_BR"))))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            Task { await refreshPrices() }
                        } label: {
                            if isRefreshing {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("Atualizar preços", systemImage: "arrow.clockwise")
                            }
                        }
                        .secondaryButton()
                        .disabled(isRefreshing)
                    }
                    if let refreshMessage {
                        Text(refreshMessage)
                            .font(.caption).foregroundStyle(.orange)
                    }
                    ForEach(investments) { investment in
                        investmentRow(investment)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Investimentos")
        .toolbar { AppToolbar() }
        .sheet(isPresented: $showingNew) { InvestmentFormView(investment: nil) }
        .sheet(item: $editing) { investment in InvestmentFormView(investment: investment) }
        .task {
            // Atualiza sozinho ao abrir se a cotação tiver mais de 15 min
            if let lastUpdate, Date().timeIntervalSince(lastUpdate) > 15 * 60 {
                await refreshPrices()
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Valor atual").font(.caption).foregroundStyle(.secondary)
                    Text(money(totalValue, hidden: hideValues))
                        .font(.title.weight(.bold))
                    Text("Investido: \(money(totalInvested, hidden: hideValues))")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("\(totalResult >= 0 ? "+" : "")\(money(totalResult, hidden: hideValues)) (\(percentText(totalResultPercent)))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(totalResult >= 0 ? Theme.deepGreen : .red)
                }
                Spacer()
                if byType.count > 1 {
                    Chart(byType, id: \.type) { item in
                        SectorMark(angle: .value("Valor", item.total),
                                   innerRadius: .ratio(0.62), angularInset: 1.5)
                            .foregroundStyle(by: .value("Tipo", item.type))
                            .cornerRadius(4)
                    }
                    .frame(width: 130, height: 130)
                    .chartLegend(position: .bottom, spacing: 4)
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private func investmentRow(_ investment: Investment) -> some View {
        let share = totalValue > 0 ? investment.currentValue / totalValue * 100 : 0
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(investment.ticker.isEmpty ? investment.name : investment.ticker)
                        .font(.headline)
                    Text(investment.type.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.vividGreen.opacity(0.16), in: Capsule())
                    if let change = investment.dayChangePercent {
                        Text("\(percentText(change)) hoje")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(change >= 0 ? Theme.deepGreen : .red)
                    }
                }
                if !investment.ticker.isEmpty, investment.name != investment.ticker {
                    Text(investment.name).font(.caption).foregroundStyle(.secondary)
                }
                Text("\(investment.quantity.formatted(.number.locale(Locale(identifier: "pt_BR")))) × \(money(investment.currentPrice, hidden: hideValues)) · PM \(money(investment.averagePrice, hidden: hideValues))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(money(investment.currentValue, hidden: hideValues))
                    .fontWeight(.semibold)
                Text("\(investment.result >= 0 ? "+" : "")\(money(investment.result, hidden: hideValues)) (\(percentText(investment.resultPercent)))")
                    .font(.caption)
                    .foregroundStyle(investment.result >= 0 ? Theme.deepGreen : .red)
                Text("\(share.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))% da carteira")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Menu {
                Button("Editar", systemImage: "pencil") { editing = investment }
                Button("Excluir", systemImage: "trash", role: .destructive) {
                    context.delete(investment)
                }
            } label: { Image(systemName: "ellipsis.circle") }
        }
        .padding(14)
        .glassCard()
    }

    private func refreshPrices() async {
        let withTicker = investments.filter { $0.type.usesTicker && !$0.ticker.isEmpty }
        guard !withTicker.isEmpty else { return }
        isRefreshing = true
        refreshMessage = nil
        var failures = 0
        for investment in withTicker {
            do {
                let quote = try await YahooFinance.quote(ticker: investment.ticker)
                investment.currentPrice = quote.price
                investment.dayChangePercent = quote.dayChangePercent
                investment.lastQuoteAt = Date()
            } catch {
                failures += 1 // mantém o último preço conhecido
            }
        }
        isRefreshing = false
        if failures > 0 {
            refreshMessage = "Não consegui atualizar \(failures) ativo(s) agora — mantive o último preço. Você pode editar manualmente."
        }
    }
}

struct InvestmentFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let investment: Investment?

    @State private var type: InvestmentType = .acao
    @State private var ticker = ""
    @State private var name = ""
    @State private var quantityText = ""
    @State private var averageText = ""
    @State private var currentText = ""
    @State private var searchResults: [YahooFinance.SearchResult] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tipo", selection: $type) {
                    ForEach(InvestmentType.allCases) { Text($0.rawValue).tag($0) }
                }

                if type.usesTicker {
                    Section("Buscar no Yahoo Finance") {
                        HStack {
                            TextField("Ticker ou nome (ex.: PETR4, MXRF11)", text: $ticker)
                                #if os(iOS)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                #endif
                                .onChange(of: ticker) { _, newValue in
                                    scheduleSearch(newValue)
                                }
                            if isSearching { ProgressView().controlSize(.small) }
                        }
                        ForEach(searchResults) { result in
                            Button {
                                Task { await select(result) }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(result.displaySymbol).fontWeight(.semibold)
                                        Text(result.exchange)
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text(result.name)
                                        .font(.caption).foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Dados do ativo") {
                    TextField(type.usesTicker ? "Nome da empresa/fundo" : "Nome (ex.: CDB Banco X, Tesouro Renda+)",
                              text: $name)
                    TextField("Quantidade", text: $quantityText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    TextField("Preço médio / valor aplicado por unidade (R$)", text: $averageText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    TextField("Preço atual (R$)", text: $currentText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    if type.usesTicker {
                        Text("O preço atual é preenchido pelo Yahoo Finance ao selecionar o ativo, mas pode ser editado manualmente.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(investment == nil ? "Novo ativo" : "Editar ativo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                                  && ticker.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let investment {
                    type = investment.type
                    ticker = investment.ticker
                    name = investment.name
                    quantityText = formatNumber(investment.quantity)
                    averageText = formatNumber(investment.averagePrice)
                    currentText = formatNumber(investment.currentPrice)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 560)
        #endif
    }

    private func formatNumber(_ value: Double) -> String {
        String(value).replacingOccurrences(of: ".", with: ",")
    }
    private func parse(_ text: String) -> Double {
        Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private func scheduleSearch(_ query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else {
            searchResults = []
            return
        }
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            isSearching = true
            let results = (try? await YahooFinance.search(trimmed)) ?? []
            if !Task.isCancelled {
                searchResults = results
                isSearching = false
            }
        }
    }

    private func select(_ result: YahooFinance.SearchResult) async {
        ticker = result.displaySymbol
        name = result.name
        // FII da B3 costuma terminar em 11; ETF também — mantém o tipo
        // escolhido, só ajusta se o Yahoo indicar fundo.
        if result.quoteType == "MUTUALFUND" || result.displaySymbol.hasSuffix("11") {
            type = .fii
        }
        searchResults = []
        if let quote = try? await YahooFinance.quote(ticker: result.symbol) {
            currentText = formatNumber(quote.price)
        }
    }

    private func save() {
        let cleanTicker = ticker.trimmingCharacters(in: .whitespaces).uppercased()
            .replacingOccurrences(of: ".SA", with: "")
        if let investment {
            investment.ticker = type.usesTicker ? cleanTicker : ""
            investment.name = name.isEmpty ? cleanTicker : name
            investment.typeRaw = type.rawValue
            investment.quantity = parse(quantityText)
            investment.averagePrice = parse(averageText)
            investment.currentPrice = parse(currentText)
        } else {
            context.insert(Investment(
                ticker: type.usesTicker ? cleanTicker : "",
                name: name.isEmpty ? cleanTicker : name,
                type: type,
                quantity: parse(quantityText),
                averagePrice: parse(averageText),
                currentPrice: parse(currentText)))
        }
        dismiss()
    }
}
