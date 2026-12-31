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
    @State private var market: MarketData.Snapshot?
    @State private var marketLoading = false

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
        ScreenScaffold {
            ScreenHeader(title: "Investimentos", eyebrow: "Carteira", subtitle: "Ativos e cotações do dia.") {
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
                marketPanel
            } else {
                summaryCard
                marketPanel
                positionsHeader
                // Linha reservada: a mensagem de falha não empurra
                // a lista de posições para baixo.
                Text(refreshMessage ?? " ")
                    .font(DS.caption)
                    .foregroundStyle(Theme.warningText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, minHeight: 32,
                           alignment: .leading)
                    .accessibilityHidden(refreshMessage == nil)
                positionsCard
            }
        }
        .sheet(isPresented: $showingNew) { InvestmentFormView(investment: nil) }
        .sheet(item: $editing) { investment in InvestmentFormView(investment: investment) }
        .task {
            // Painel de mercado: cache na hora, busca ao abrir.
            market = MarketData.cached()
            await refreshMarket()
            // Atualiza sozinho ao abrir se a cotação tiver mais de 15 min
            if let lastUpdate, Date().timeIntervalSince(lastUpdate) > 15 * 60 {
                await refreshPrices()
            }
        }
    }


    // MARK: - Painel de mercado (faixa de cotações)

    /// Dólar, Ibovespa, CDI e inflação, como nos canais de notícia
    /// financeira: valor, seta e variação. Fonte pública sem
    /// chave, cache do último valor bom; sem cotação, texto
    /// discreto no lugar — nunca número inventado.
    private var marketPanel: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            CardHeader(title: "Mercado hoje",
                       icon: "chart.line.uptrend.xyaxis",
                       subtitle: marketSubtitle) {
                Button {
                    Task { await refreshMarket() }
                } label: {
                    Group {
                        if marketLoading {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(DS.iconFontS)
                                .foregroundStyle(Theme.accentText)
                        }
                    }
                    .frame(width: 36, height: 36)
                    .background(Theme.supportAccentFill,
                                in: RoundedRectangle(cornerRadius: DS.radiusS,
                                                     style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: DS.radiusS,
                                                   style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(marketLoading)
                .accessibilityLabel("Atualizar mercado")
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 168), spacing: DS.space4)],
                alignment: .leading, spacing: DS.space4
            ) {
                marketCell(label: "Dólar", caption: "Comercial",
                           indicator: market?.dollar,
                           valueText: { money($0, hidden: false) },
                           changeSuffix: "%")
                marketCell(label: "Ibovespa", caption: "Bolsa",
                           indicator: market?.ibovespa,
                           valueText: { pointsText($0) },
                           changeSuffix: "%")
                marketCell(label: "CDI", caption: "Ao ano",
                           indicator: market?.cdi,
                           valueText: { percentValueText($0) },
                           changeSuffix: " p.p.")
                marketCell(label: "Inflação", caption: "IPCA em 12 meses",
                           indicator: market?.inflation,
                           valueText: { percentValueText($0) },
                           changeSuffix: " p.p.")
            }
        }
        .appCard()
    }

    private var marketSubtitle: String {
        guard let updated = marketUpdatedAt else {
            return "Dólar, bolsa, CDI e inflação."
        }
        return "Atualizado \(updated.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "pt_BR"))))"
    }

    private var marketUpdatedAt: Date? {
        [market?.dollar, market?.ibovespa, market?.cdi, market?.inflation]
            .compactMap { $0?.updatedAt }.max()
    }

    private func refreshMarket() async {
        guard !marketLoading else { return }
        marketLoading = true
        market = await MarketData.fetch()
        marketLoading = false
    }

    private func pointsText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0))
            .locale(Locale(identifier: "pt_BR"))) + " pts"
    }

    private func percentValueText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2))
            .locale(Locale(identifier: "pt_BR"))) + "%"
    }

    @ViewBuilder
    private func marketCell(label: String, caption: String,
                            indicator: MarketData.Indicator?,
                            valueText: (Double) -> String,
                            changeSuffix: String) -> some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            HStack(alignment: .firstTextBaseline, spacing: DS.space2) {
                Text(label.uppercased())
                    .font(DS.caption.weight(.bold))
                    .tracking(1.2)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(caption)
                    .captionStyle()
                    .lineLimit(1)
            }
            .foregroundStyle(Theme.secondaryText)

            if let indicator {
                Text(valueText(indicator.value))
                    .font(Font.system(size: 24, weight: .heavy))
                    .tracking(-0.4)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let change = indicator.change {
                    let up = change > 0.0001
                    let down = change < -0.0001
                    HStack(spacing: DS.space1) {
                        Image(systemName: up ? "arrow.up.right"
                              : down ? "arrow.down.right" : "minus")
                            .font(DS.iconFontS)
                            .accessibilityHidden(true)
                        Text(changeText(change, suffix: changeSuffix))
                            .font(DS.secondary.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    .foregroundStyle(up ? Theme.accentText
                                     : down ? Theme.dangerRed
                                     : Theme.secondaryText)
                    .padding(.horizontal, DS.space2)
                    .frame(minHeight: 26)
                    .background((up ? Theme.accentText
                                 : down ? Theme.dangerRed
                                 : Theme.secondaryText).opacity(0.12),
                                in: Capsule())
                } else {
                    Text("Variação indisponível")
                        .captionStyle()
                        .lineLimit(1)
                        .frame(minHeight: 26)
                }
            } else {
                Text(marketLoading ? "Buscando cotação" : "Sem cotação agora")
                    .font(Font.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minHeight: 29, alignment: .leading)
                Text(caption)
                    .captionStyle()
                    .lineLimit(1)
                    .frame(minHeight: 26)
            }
        }
        // Altura travada: com cotação, sem cotação ou buscando,
        // a célula da grade tem o mesmo tamanho.
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: 88)
        .padding(DS.space4)
        .background(Theme.surfaceFill,
                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                .strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(marketAccessibility(
            label: label, caption: caption, indicator: indicator,
            valueText: valueText, changeSuffix: changeSuffix))
    }

    private func changeText(_ change: Double, suffix: String) -> String {
        let sign = change > 0.0001 ? "+" : ""
        let number = change.formatted(
            .number.precision(.fractionLength(2))
                .locale(Locale(identifier: "pt_BR")))
        return "\(sign)\(number)\(suffix)"
    }

    private func marketAccessibility(
        label: String, caption: String,
        indicator: MarketData.Indicator?,
        valueText: (Double) -> String,
        changeSuffix: String) -> String {
        guard let indicator else { return "\(label), sem cotação agora" }
        var text = "\(label), \(caption), \(valueText(indicator.value))"
        if let change = indicator.change {
            let direction = change > 0.0001 ? "alta de"
                : change < -0.0001 ? "queda de" : "estável em"
            text += ", \(direction) \(changeText(abs(change), suffix: changeSuffix))"
        }
        return text
    }

    // MARK: - Resumo

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: DS.space4) {
            HStack(alignment: .center, spacing: DS.space4) {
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
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: DS.space2)
                // Espaço do anel sempre reservado: 1 tipo ou vários,
                // o resumo não muda de altura nem de largura útil.
                Group {
                    if byType.isEmpty {
                        Color.clear
                    } else {
                        allocationDonut
                    }
                }
                .frame(width: 120, height: 120)
                .accessibilityHidden(true)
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

            if !byType.isEmpty {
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
                .minimumScaleFactor(0.7)
                .frame(width: 112, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private static func typeColor(_ type: String) -> Color {
        switch type {
        case InvestmentType.acao.rawValue: return Theme.deepGreen
        case InvestmentType.fii.rawValue: return Color(red: 0.145, green: 0.388, blue: 0.922) // #2563EB
        case InvestmentType.rendaFixa.rawValue: return Color(red: 0.918, green: 0.345, blue: 0.047) // #EA580C
        case InvestmentType.tesouro.rawValue: return Color(red: 0.031, green: 0.569, blue: 0.698) // #0891B2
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
            .buttonStyle(PressScaleButtonStyle())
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
        .appCard()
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
                    .minimumScaleFactor(0.7)
                Text("\(investment.result >= 0 ? "+" : "")\(money(investment.result, hidden: hideValues)) (\(percentText(investment.resultPercent)))")
                    .font(DS.caption)
                    .monospacedDigit()
                    .foregroundStyle(investment.result >= 0 ? Theme.accentText : Theme.dangerText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("\(share.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))))% da carteira")
                    .captionStyle()
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Button { editing = investment } label: {
                Image(systemName: "pencil")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Editar ativo \(investment.name)")
        }
        .padding(.vertical, DS.space3)
        .frame(minHeight: 86)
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
    /// true depois de a pessoa digitar o preço médio na mão:
    /// a cotação automática nunca sobrescreve esse valor.
    @State private var averageEdited = false
    /// Último preço médio vindo da cotação, para separar digitação
    /// manual de preenchimento automático.
    @State private var autoAverageText: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: investment == nil ? "Adicionar ativo" : "Editar ativo",
                        subtitle: type.rawValue,
                        eyebrow: "Investimentos", icon: "chart.line.uptrend.xyaxis",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    typeSelector

                    // Busca sempre presente (inativa nos tipos sem
                    // ticker): trocar o tipo não desloca "Dados".
                    VStack(alignment: .leading, spacing: DS.space2) {
                        FormSectionLabel(text: "Buscar no Yahoo Finance")
                        GroupedCard {
                            searchRow
                            ForEach(searchResults) { result in
                                        searchResultRow(result)
                            }
                        }
                    }
                    .opacity(type.usesTicker ? 1 : DS.disabledOpacity)
                    .disabled(!type.usesTicker)
                    .accessibilityHidden(!type.usesTicker)

                    VStack(alignment: .leading, spacing: DS.space2) {
                        FormSectionLabel(text: "Dados")
                        GroupedCard {
                            FieldRow(label: type.usesTicker ? "Nome da empresa/fundo" : "Nome",
                                     placeholder: type.usesTicker ? "Ex.: Petrobras" : "Ex.: CDB Banco X, Tesouro Renda+",
                                     text: $name)
                            FieldRow(label: "Quantidade", placeholder: "0",
                                     text: $quantityText, decimal: true)
                            FieldRow(label: "Preço médio por unidade (R$)", placeholder: "0,00",
                                     text: averageBinding, decimal: true)
                            FieldRow(label: "Preço atual (R$)", placeholder: "0,00",
                                     text: $currentText, decimal: true)
                        }
                        Text("Preço médio e preço atual vêm da cotação ao selecionar o ativo. Apague e digite o valor real quando quiser: a cotação não sobrescreve o preço médio digitado.")
                            .captionStyle()
                            .opacity(type.usesTicker ? 1 : DS.disabledOpacity)
                            .accessibilityHidden(!type.usesTicker)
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
        .safeAreaInset(edge: .bottom) { footer }
        .onAppear {
            if let investment {
                type = investment.type
                ticker = investment.ticker
                name = investment.name
                quantityText = formatNumber(investment.quantity)
                averageText = formatNumber(investment.averagePrice)
                currentText = formatNumber(investment.currentPrice)
                // Preço médio salvo é valor real: cotação nova
                // atualiza só o preço atual.
                averageEdited = true
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 640)
        #endif
    }

    // MARK: - Tipo (grade com todos os tipos à vista, sem menu)

    private var typeSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            FormSectionLabel(text: "Tipo")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112),
                                         spacing: DS.space2)],
                      spacing: DS.space2) {
                ForEach(InvestmentType.allCases) { option in
                    typeChip(option)
                }
            }
        }
    }

    private func typeChip(_ option: InvestmentType) -> some View {
        let selected = type == option
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                type = option
            }
        } label: {
            HStack(spacing: DS.space2) {
                Image(systemName: typeIcon(option))
                    .font(DS.iconFontS)
                    .accessibilityHidden(true)
                Text(option.rawValue)
                    .font(DS.button)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Theme.graphite : Color.primary)
            .padding(.horizontal, DS.space2)
            .frame(maxWidth: .infinity)
            .frame(height: DS.buttonHeight)
            .background {
                Capsule().fill(selected
                               ? AnyShapeStyle(Theme.vividGreen)
                               : AnyShapeStyle(Theme.surfaceFill))
            }
            .overlay(
                Capsule().strokeBorder(selected ? Color.clear
                                       : Theme.surfaceStroke,
                                       lineWidth: DS.hairline)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Tipo \(option.rawValue)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func typeIcon(_ option: InvestmentType) -> String {
        switch option {
        case .acao: return "chart.line.uptrend.xyaxis"
        case .fii: return "building.2.fill"
        case .rendaFixa: return "percent"
        case .tesouro: return "landmark.fill"
        case .outro: return "square.grid.2x2.fill"
        }
    }

    // MARK: - Rodapé

    private var saveDisabled: Bool {
        name.trimmingCharacters(in: .whitespaces).isEmpty
            && ticker.trimmingCharacters(in: .whitespaces).isEmpty
    }

    @ViewBuilder
    private var footer: some View {
        if investment != nil {
            editFooter
        } else {
            SheetFooter(primaryTitle: "Adicionar ativo",
                        primaryDisabled: saveDisabled,
                        onCancel: { dismiss() },
                        onPrimary: { save() })
        }
    }

    /// Ativo da carteira: Cancelar, Excluir e Salvar lado a lado,
    /// mesma altura e mesma largura. Excluir é a lixeira vermelha
    /// animada; o fundo vermelho estende o botão até a largura da
    /// coluna (o componente não estica sozinho).
    private var editFooter: some View {
        HStack(spacing: DS.space3) {
            Button { dismiss() } label: {
                Text("Cancelar").frame(maxWidth: .infinity)
            }
            .secondaryButton()
            .frame(maxWidth: .infinity)
            TrashDeleteButton(label: "Excluir", showsTitle: true) {
                if let investment { context.delete(investment) }
                dismiss()
            }
            .frame(maxWidth: .infinity, minHeight: DS.buttonHeight)
            .background(Theme.dangerRed,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            Button { save() } label: {
                Text("Salvar").frame(maxWidth: .infinity)
            }
            .primaryButton()
            .disabled(saveDisabled)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Salvar alterações")
        }
        .padding(.horizontal, DS.space6)
        .padding(.vertical, DS.space3)
        .frame(maxWidth: DS.sheetContentWidth)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(Theme.sheetBackground)
                .overlay(alignment: .top) { Hairline() }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// Preço médio editável: digitação manual marca o campo e a
    /// cotação automática para de sobrescrever o valor.
    private var averageBinding: Binding<String> {
        Binding(get: { averageText },
                set: { newValue in
                    averageText = newValue
                    if newValue != autoAverageText {
                        averageEdited = true
                    }
                })
    }

    private var searchRow: some View {
        HStack(spacing: DS.space3) {
            Image(systemName: "magnifyingglass")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            TextField("Ticker ou nome (ex.: PETR4, MXRF11)", text: $ticker)
                .font(DS.body)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                #if os(iOS)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                #endif
                .onChange(of: ticker) { _, newValue in
                    scheduleSearch(newValue)
                }
                .onSubmit {
                    // Ticker digitado na mão, sem tocar num resultado:
                    // busca a cotação do mesmo jeito.
                    Task { await applyQuote(ticker: ticker) }
                }
            // Espaço do indicador reservado: buscar não muda a
            // largura do campo.
            Group {
                if isSearching { ProgressView().controlSize(.small) }
            }
            .frame(width: 20, height: 20)
        }
        .padding(.horizontal, DS.space4)
        .frame(minHeight: DS.fieldHeight)
        .background(Theme.surfaceFill,
                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                         style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                .strokeBorder(searchFocused ? Theme.vividGreen
                              : Theme.surfaceStroke,
                              lineWidth: searchFocused ? DS.focusRing
                              : DS.hairline)
        )
        .animation(.easeInOut(duration: 0.18), value: searchFocused)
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
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM,
                                 style: .continuous)
                    .strokeBorder(Theme.surfaceStroke,
                                  lineWidth: DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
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
        searchTask?.cancel()
        searchResults = []
        await applyQuote(ticker: result.symbol)
    }

    /// Cotação atual entra no preço atual e, de partida, no preço
    /// médio. Preço médio digitado na mão fica intacto; campo vazio
    /// volta a receber a cotação na próxima seleção.
    private func applyQuote(ticker symbol: String) async {
        let trimmed = symbol.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let quote = try? await YahooFinance.quote(ticker: trimmed)
        else { return }
        currentText = formatNumber(quote.price)
        if !averageEdited || averageText.isEmpty {
            averageText = formatNumber(quote.price)
            autoAverageText = averageText
            averageEdited = false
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
