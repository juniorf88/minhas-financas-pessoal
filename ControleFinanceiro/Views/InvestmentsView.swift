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
            VStack(alignment: .leading, spacing: DS.space6) {
                ScreenHeader(title: "Investimentos") {
                    Button { showingNew = true } label: {
                        Label("Adicionar", systemImage: "plus")
                    }
                    .primaryButton()
                    .accessibilityLabel("Adicionar ativo")
                }

                if investments.isEmpty {
                    EmptyStateView(icon: "chart.line.uptrend.xyaxis",
                                   title: "Carteira vazia",
                                   message: "Ações, FIIs, renda fixa e Tesouro.")
                } else {
                    summaryCard
                    positionsHeader
                    if let refreshMessage {
                        Text(refreshMessage)
                            .font(DS.caption)
                            .foregroundStyle(Theme.warningText)
                    }
                    positionsCard
                }
            }
            .padding(.horizontal, DS.space4)
            .padding(.vertical, DS.space6)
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

    // MARK: - Resumo

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.space6) {
            HStack(alignment: .center, spacing: DS.space6) {
                VStack(alignment: .leading, spacing: DS.space2) {
                    Text("PATRIMÔNIO")
                        .font(DS.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Text(money(totalValue, hidden: hideValues))
                        .valueStyle(large: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("Investido \(money(totalInvested, hidden: hideValues))")
                        .secondaryStyle()
                }
                Spacer(minLength: DS.space2)
                if byType.count > 1 {
                    allocationDonut
                }
            }

            Hairline()

            HStack(alignment: .top, spacing: DS.space4) {
                MetricColumn(label: "Resultado",
                             value: "\(totalResult >= 0 ? "+" : "")\(money(totalResult, hidden: hideValues))",
                             color: totalResult >= 0 ? Theme.accentText : Theme.dangerText)
                MetricColumn(label: "Rentabilidade",
                             value: percentText(totalResultPercent),
                             color: totalResult >= 0 ? Theme.accentText : Theme.dangerText)
                MetricColumn(label: "Posições",
                             value: "\(investments.count)")
            }

            if byType.count > 1 {
                Hairline()
                VStack(spacing: DS.space3) {
                    ForEach(byType, id: \.type) { item in
                        allocationRow(item)
                    }
                }
            }
        }
        .appCard()
        .elevation(.floating)
    }

    private var allocationDonut: some View {
        Chart(byType, id: \.type) { item in
            SectorMark(angle: .value("Valor", item.total),
                       innerRadius: .ratio(0.64), angularInset: 1.5)
                .foregroundStyle(by: .value("Tipo", item.type))
                .cornerRadius(DS.radiusXS)
        }
        .chartForegroundStyleScale(
            domain: byType.map(\.type),
            range: byType.map { Self.typeColor($0.type) })
        .chartLegend(.hidden)
        .frame(width: 120, height: 120)
        .accessibilityHidden(true)
    }

    private func allocationRow(_ item: (type: String, total: Double)) -> some View {
        let share = totalValue > 0 ? item.total / totalValue * 100 : 0
        return HStack(spacing: DS.space3) {
            Circle()
                .fill(Self.typeColor(item.type))
                .frame(width: DS.space2, height: DS.space2)
            Text(item.type)
                .font(DS.secondary)
                .lineLimit(1)
            Spacer(minLength: DS.space2)
            Text("\(share.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))%")
                .font(DS.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 44, alignment: .trailing)
            Text(money(item.total, hidden: hideValues))
                .itemTitleStyle()
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 88, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private static func typeColor(_ type: String) -> Color {
        switch type {
        case InvestmentType.acao.rawValue: return Theme.deepGreen
        case InvestmentType.fii.rawValue: return Color(red: 0.25, green: 0.38, blue: 0.55)
        case InvestmentType.rendaFixa.rawValue: return Color(red: 0.65, green: 0.38, blue: 0.22)
        case InvestmentType.tesouro.rawValue: return Color(red: 0.15, green: 0.45, blue: 0.42)
        default: return Theme.secondaryText
        }
    }

    // MARK: - Posições

    private var positionsHeader: some View {
        HStack(alignment: .center, spacing: DS.space3) {
            Text("Posições")
                .cardTitleStyle()
            Text("\(investments.count)")
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            Spacer(minLength: DS.space2)
            if let lastUpdate {
                Text("Atualizado \(lastUpdate.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "pt_BR"))))")
                    .captionStyle()
                    .lineLimit(1)
            }
            Button {
                Task { await refreshPrices() }
            } label: {
                Group {
                    if isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(DS.iconFont)
                            .foregroundStyle(Theme.accentText)
                    }
                }
                .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                .background(Theme.surfaceFill, in: Circle())
                .overlay(Circle().strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(isRefreshing)
            .accessibilityLabel("Atualizar preços")
        }
    }

    private var positionsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(investments.enumerated()), id: \.element.id) { index, investment in
                if index > 0 { Hairline() }
                investmentRow(investment)
            }
        }
        .padding(.horizontal, DS.space6)
        .glassCard()
    }

    private func investmentRow(_ investment: Investment) -> some View {
        let share = totalValue > 0 ? investment.currentValue / totalValue * 100 : 0
        return HStack(alignment: .center, spacing: DS.space3) {
            VStack(alignment: .leading, spacing: DS.space1) {
                HStack(spacing: DS.space2) {
                    Text(investment.ticker.isEmpty ? investment.name : investment.ticker)
                        .font(DS.cardTitleStrong)
                        .lineLimit(1)
                    if let change = investment.dayChangePercent {
                        Text(percentText(change))
                            .font(DS.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(change >= 0 ? Theme.accentText : Theme.dangerText)
                    }
                }
                Text(detailText(investment))
                    .captionStyle()
                    .lineLimit(1)
                Text("\(investment.quantity.formatted(.number.locale(Locale(identifier: "pt_BR")))) × \(money(investment.currentPrice, hidden: hideValues)) · PM \(money(investment.averagePrice, hidden: hideValues))")
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            VStack(alignment: .trailing, spacing: DS.space1) {
                Text(money(investment.currentValue, hidden: hideValues))
                    .itemTitleStyle()
                    .monospacedDigit()
                    .lineLimit(1)
                Text("\(investment.result >= 0 ? "+" : "")\(money(investment.result, hidden: hideValues)) (\(percentText(investment.resultPercent)))")
                    .font(DS.caption)
                    .monospacedDigit()
                    .foregroundStyle(investment.result >= 0 ? Theme.accentText : Theme.dangerText)
                    .lineLimit(1)
                Text("\(share.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))% da carteira")
                    .captionStyle()
                    .lineLimit(1)
            }
            Button { editing = investment } label: {
                Image(systemName: "pencil")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Editar ativo \(investment.name)")
        }
        .padding(.vertical, DS.space4)
        .contentShape(Rectangle())
        .onTapGesture { editing = investment }
        .accessibilityAction(named: "Editar ativo") { editing = investment }
    }

    private func detailText(_ investment: Investment) -> String {
        if !investment.ticker.isEmpty, investment.name != investment.ticker {
            return "\(investment.type.rawValue) · \(investment.name)"
        }
        return investment.type.rawValue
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
            refreshMessage = "Falha na atualização de \(failures) ativo(s). Último preço mantido; edição manual disponível."
        }
    }
}

// MARK: - Formulário de ativo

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
        VStack(spacing: 0) {
            SheetHeader(title: investment == nil ? "Adicionar ativo" : "Editar ativo",
                        subtitle: type.rawValue) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    GroupedCard {
                        FormRow(label: "Tipo") {
                            Picker("Tipo", selection: $type) {
                                ForEach(InvestmentType.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .tint(Theme.accentText)
                        }
                    }

                    if type.usesTicker {
                        VStack(alignment: .leading, spacing: DS.space2) {
                            FormSectionLabel(text: "Buscar no Yahoo Finance")
                            GroupedCard {
                                searchRow
                                ForEach(searchResults) { result in
                                    Hairline()
                                    searchResultRow(result)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: DS.space2) {
                        FormSectionLabel(text: "Dados")
                        GroupedCard {
                            FieldRow(label: type.usesTicker ? "Nome da empresa/fundo" : "Nome",
                                     placeholder: type.usesTicker ? "Ex.: Petrobras" : "Ex.: CDB Banco X, Tesouro Renda+",
                                     text: $name)
                            Hairline()
                            FieldRow(label: "Quantidade", placeholder: "0",
                                     text: $quantityText, decimal: true)
                            Hairline()
                            FieldRow(label: "Preço médio por unidade (R$)", placeholder: "0,00",
                                     text: $averageText, decimal: true)
                            Hairline()
                            FieldRow(label: "Preço atual (R$)", placeholder: "0,00",
                                     text: $currentText, decimal: true)
                        }
                        if type.usesTicker {
                            Text("Preço do Yahoo Finance ao selecionar o ativo. Edição manual disponível.")
                                .captionStyle()
                                .padding(.horizontal, DS.space1)
                        }
                    }

                    if let investment {
                        Button(role: .destructive) {
                            context.delete(investment)
                            dismiss()
                        } label: {
                            Label("Excluir ativo", systemImage: "trash")
                                .frame(maxWidth: .infinity, minHeight: DS.space12)
                        }
                        .destructiveButton()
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
                Text(investment == nil ? "Adicionar ativo" : "Salvar alterações")
                    .frame(maxWidth: .infinity, minHeight: DS.space12)
            }
            .primaryButton()
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                      && ticker.trimmingCharacters(in: .whitespaces).isEmpty)
            .padding(.horizontal, DS.space6)
            .padding(.vertical, DS.space3)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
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
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 560)
        #endif
    }

    private var searchRow: some View {
        HStack(spacing: DS.space3) {
            Image(systemName: "magnifyingglass")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            TextField("Ticker ou nome (ex.: PETR4, MXRF11)", text: $ticker)
                .font(DS.body)
                #if os(iOS)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                #endif
                .onChange(of: ticker) { _, newValue in
                    scheduleSearch(newValue)
                }
            if isSearching { ProgressView().controlSize(.small) }
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space2)
    }

    private func searchResultRow(_ result: YahooFinance.SearchResult) -> some View {
        Button {
            Task { await select(result) }
        } label: {
            HStack(spacing: DS.space3) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(result.displaySymbol)
                        .itemTitleStyle()
                        .lineLimit(1)
                    Text(result.name)
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: DS.space2)
                Text(result.exchange)
                    .captionStyle()
                    .lineLimit(1)
            }
            .frame(minHeight: DS.space12)
            .padding(.vertical, DS.space2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(result.displaySymbol), \(result.name)")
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
