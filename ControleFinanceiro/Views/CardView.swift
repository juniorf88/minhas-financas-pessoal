import SwiftUI
import SwiftData

/// Cartões de crédito: saldo das faturas em destaque no topo e cada
/// cartão como card visual no gradiente profundo → grafite, com
/// fatura dominante e barra fina de uso do limite. Assinaturas e
/// compras num quadro só, com aba segmentada. Assinaturas
/// recorrentes geram a cobrança do mês sozinhas.
/// Sem cartão, só o estado vazio; o botão de adicionar fica no
/// cabeçalho, como nas outras telas.
struct CardView: View {
    @AppStorage("hideValues") private var hideValues = false
    @Environment(\.modelContext) private var context
    @Query(sort: \CardConfig.createdAt) private var cards: [CardConfig]
    @Query(sort: \CardPurchase.purchaseDate, order: .reverse) private var purchases: [CardPurchase]
    @Query(sort: \CardSubscription.name) private var subscriptions: [CardSubscription]
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var showingNew = false
    @State private var editing: CardConfig?
    @State private var deleting: CardConfig?
    @State private var paying: CardConfig?
    @State private var showingNewPurchase = false
    @State private var editingPurchase: CardPurchase?
    @State private var showingNewSubscription = false
    @State private var editingSubscription: CardSubscription?
    @State private var deletingSubscription: CardSubscription?
    @State private var listTab: CardListTab = .assinaturas

    /// Aba do quadro único de assinaturas e compras.
    private enum CardListTab: Hashable {
        case assinaturas
        case compras
    }

    private var totalInvoice: Double { Calc.currentInvoice(purchases: purchases) }
    private var totalLimit: Double { cards.reduce(0) { $0 + $1.limit } }
    private var totalAvailable: Double {
        totalLimit - Calc.cardCommitted(purchases: purchases)
    }

    /// Total mensal das assinaturas ativas (pausada/encerrada fora).
    private var subscriptionsMonthlyTotal: Double {
        subscriptions.filter { $0.isActive && !$0.isEnded }
            .reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        ScreenScaffold {
            ScreenHeader(title: "Cartões", eyebrow: "Faturas",
                         subtitle: "Limites, faturas e assinaturas.") {
                Button { showingNew = true } label: {
                    Label("Adicionar", systemImage: "plus")
                }
                .primaryButton()
                .accessibilityLabel("Adicionar cartão")
            }

            if cards.isEmpty && purchases.isEmpty {
                EmptyStateView(icon: "creditcard",
                               title: "Nenhum cartão ainda",
                               message: "Banco, limite e vencimento. Fechamento é opcional.")
            } else {
                BalanceHeroCard(
                    eyebrow: "Faturas do mês",
                    value: totalInvoice,
                    hidden: hideValues,
                    caption: cards.count == 1 ? "1 cartão"
                        : "\(cards.count) cartões",
                    metrics: [
                        (label: "Assinaturas/mês",
                         value: money(subscriptionsMonthlyTotal,
                                      hidden: hideValues)),
                        (label: "Limite total",
                         value: money(totalLimit, hidden: hideValues)),
                        (label: "Disponível",
                         value: money(totalAvailable, hidden: hideValues))
                    ])

                if !cards.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320),
                                                 spacing: DS.space4)],
                              spacing: DS.space4) {
                        ForEach(cards) { card in
                            cardCard(card)
                        }
                    }
                }

                // Quadro único: assinaturas e compras no mesmo
                // card, com aba segmentada e um só botão de
                // adicionar, conforme a aba ativa.
                VStack(alignment: .leading, spacing: DS.space4) {
                    CardHeader(
                        title: "Assinaturas e compras",
                        icon: listTab == .assinaturas
                            ? "arrow.triangle.2.circlepath"
                            : "creditcard.fill",
                        subtitle: listTab == .assinaturas
                            ? (subscriptions.isEmpty ? nil
                               : "Total mensal: \(money(subscriptionsMonthlyTotal, hidden: hideValues))")
                            : (purchases.isEmpty ? nil
                               : purchases.count == 1 ? "1 compra"
                               : "\(purchases.count) compras")) {
                        Button {
                            if listTab == .assinaturas {
                                showingNewSubscription = true
                            } else {
                                showingNewPurchase = true
                            }
                        } label: {
                            Label("Adicionar", systemImage: "plus")
                        }
                        .tertiaryButton()
                        .accessibilityLabel(listTab == .assinaturas
                                            ? "Adicionar assinatura"
                                            : "Adicionar compra")
                        .disabled(cards.isEmpty)
                    }

                    AppSegmentedControl(
                        selection: $listTab,
                        options: [(.assinaturas, "Assinaturas"),
                                  (.compras, "Compras")])

                    if listTab == .assinaturas {
                        subscriptionsContent
                    } else {
                        purchasesContent
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()
                .animation(.easeInOut(duration: 0.18), value: listTab)
            }
        }
        .sheet(isPresented: $showingNew) { CardFormView(card: nil) }
        .sheet(item: $editing) { card in CardFormView(card: card) }
        .sheet(item: $paying) { card in
            PayInvoiceView(card: card,
                           purchases: purchases(of: card),
                           accounts: accounts)
        }
        .sheet(isPresented: $showingNewPurchase) {
            CardPurchaseFormView(purchase: nil, cards: cards)
        }
        .sheet(item: $editingPurchase) { purchase in
            CardPurchaseFormView(purchase: purchase, cards: cards)
        }
        .sheet(isPresented: $showingNewSubscription) {
            SubscriptionFormView(subscription: nil, cards: cards)
        }
        .sheet(item: $editingSubscription) { subscription in
            SubscriptionFormView(subscription: subscription, cards: cards)
        }
        .sheet(item: $deletingSubscription) { subscription in
            ConfirmSheet(
                title: "Excluir a assinatura \(subscription.name)?",
                message: "Cobranças já geradas ficam no histórico, salvo se você excluir as futuras também.",
                confirmTitle: "Excluir assinatura",
                extraTitle: futureCharges(of: subscription).isEmpty
                    ? nil : "Excluir assinatura e cobranças futuras",
                onConfirm: {
                    context.delete(subscription)
                    deletingSubscription = nil
                },
                onExtra: {
                    for charge in futureCharges(of: subscription) {
                        SubscriptionService.deleteCharge(charge,
                                                        context: context)
                    }
                    context.delete(subscription)
                    deletingSubscription = nil
                },
                onCancel: { deletingSubscription = nil })
        }
        .sheet(item: $deleting) { card in
            ConfirmSheet(
                title: "Excluir o cartão \(card.name)?",
                message: deleteMessage(for: card),
                confirmTitle: "Excluir cartão",
                onConfirm: {
                    delete(card)
                    deleting = nil
                },
                onCancel: { deleting = nil })
        }
    }

    // MARK: - Conteúdo do quadro único

    @ViewBuilder
    private var subscriptionsContent: some View {
        if subscriptions.isEmpty {
            HStack(spacing: DS.space3) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                    .background(Theme.accentText.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("Nenhuma assinatura")
                        .itemTitleStyle()
                    Text("Netflix, Spotify e afins entram na fatura todo mês, sem lançamento manual.")
                        .captionStyle()
                        .lineLimit(2)
                        .frame(height: 32, alignment: .topLeading)
                }
                Spacer(minLength: DS.space2)
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(subscriptions.enumerated()),
                        id: \.element.id) { index, subscription in
                    subscriptionRow(subscription)
                    if index < subscriptions.count - 1 {
                        Rectangle()
                            .fill(Theme.surfaceStroke)
                            .frame(height: DS.hairline)
                            .padding(.leading, DS.iconTileSize + DS.space3)
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var purchasesContent: some View {
        if purchases.isEmpty {
            HStack(spacing: DS.space3) {
                Image(systemName: "creditcard")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                    .background(Theme.accentText.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("Nenhuma compra no cartão")
                        .itemTitleStyle()
                    Text("Parcelas e assinaturas mês a mês, por cartão.")
                        .captionStyle()
                        .lineLimit(2)
                        .frame(height: 32, alignment: .topLeading)
                }
                Spacer(minLength: DS.space2)
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(purchases.enumerated()),
                        id: \.element.id) { index, purchase in
                    purchaseRow(purchase)
                    if index < purchases.count - 1 {
                        Rectangle()
                            .fill(Theme.surfaceStroke)
                            .frame(height: DS.hairline)
                            .padding(.leading, DS.iconTileSize + DS.space3)
                            .accessibilityHidden(true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Dados por cartão

    private func purchases(of card: CardConfig) -> [CardPurchase] {
        Calc.purchases(of: card, in: purchases, isFirst: cards.first?.id == card.id)
    }

    private func delete(_ card: CardConfig) {
        // Exclusão completa: compras e assinaturas do cartão saem
        // junto, sem órfãs. Inclui compras antigas sem cardID se
        // este for o primeiro. Cobrança de assinatura leva o
        // lançamento ligado a ela.
        for purchase in purchases(of: card) {
            if purchase.isSubscriptionCharge {
                SubscriptionService.deleteCharge(purchase, context: context)
            } else {
                context.delete(purchase)
            }
        }
        for subscription in subscriptions where subscription.cardID == card.id {
            context.delete(subscription)
        }
        context.delete(card)
    }

    /// Cobranças futuras já geradas: mês atual em diante, sem
    /// pagamento. São as que a exclusão pode levar junto.
    private func futureCharges(of subscription: CardSubscription) -> [CardPurchase] {
        let key = SubscriptionService.currentMonthKey
        return SubscriptionService.charges(of: subscription, in: purchases)
            .filter { $0.subscriptionMonthKey >= key && $0.paidInstallments == 0 }
    }

    private func togglePause(_ subscription: CardSubscription) {
        subscription.isActive.toggle()
        if subscription.isActive {
            // Reativar gera o mês atual se ele ainda não existe.
            let key = SubscriptionService.currentMonthKey
            let exists = purchases.contains {
                $0.subscriptionID == subscription.id
                    && $0.subscriptionMonthKey == key
            }
            if !exists { subscription.lastGeneratedMonthKey = "" }
            SubscriptionService.generateCurrentMonth(context: context)
        }
    }

    private func deleteMessage(for deleting: CardConfig) -> String {
        let linked = purchases(of: deleting).count
        let subs = subscriptions.filter { $0.cardID == deleting.id }.count
        var parts: [String] = []
        if linked == 1 { parts.append("1 compra") }
        if linked > 1 { parts.append("\(linked) compras") }
        if subs == 1 { parts.append("1 assinatura") }
        if subs > 1 { parts.append("\(subs) assinaturas") }
        if parts.isEmpty { return "Sem compras ou assinaturas vinculadas." }
        return parts.joined(separator: " e ")
            + " deste cartão serão excluídas também."
    }

    // MARK: - Card visual do cartão

    /// Visual de cartão: gradiente profundo → grafite nos dois temas,
    /// texto branco, acento verde fino na barra de uso do limite.
    /// Altura igual por linha da grade (Spacer empurra o rodapé).
    private func cardCard(_ card: CardConfig) -> some View {
        let own = purchases(of: card)
        let invoice = Calc.currentInvoice(purchases: own)
        let committed = Calc.cardCommitted(purchases: own)
        let available = card.limit - committed // pode ficar negativo
        let usage = card.limit > 0 ? min(committed / card.limit, 1) : 0
        let usagePercent = card.limit > 0
            ? Int((committed / card.limit * 100).rounded()) : 0
        let muted = Color.white.opacity(0.72)

        return VStack(alignment: .leading, spacing: DS.space4) {
            Capsule()
                .fill(Theme.vividGreen)
                .frame(width: DS.space8, height: DS.space1)
                .accessibilityHidden(true)

            HStack(alignment: .center, spacing: DS.space3) {
                InstitutionBadge(name: card.name, type: .corrente, size: 48)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(card.name)
                        .font(DS.cardTitleStrong)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    HStack(spacing: DS.space2) {
                        Circle()
                            .fill(card.brand.map { AnyShapeStyle($0.selectedGradient) }
                                  ?? AnyShapeStyle(Color.clear))
                            .frame(width: DS.space2, height: DS.space2)
                            .accessibilityHidden(true)
                        Text(cardDetail(card))
                            .font(DS.caption)
                            .foregroundStyle(muted)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: DS.space2)
                HStack(spacing: 0) {
                    Button { editing = card } label: {
                        Image(systemName: "pencil")
                            .iconActionStyle()
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Editar cartão \(card.name)")
                    TrashDeleteButton(
                        label: "Excluir cartão \(card.name)") {
                        deleting = card
                    }
                }
            }

            HStack(alignment: .bottom, spacing: DS.space4) {
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("FATURA")
                        .font(DS.chip)
                        .tracking(0.8)
                        .foregroundStyle(muted)
                    Text(money(invoice, hidden: hideValues))
                        .valueStyle(large: true)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: DS.space2)
                VStack(alignment: .trailing, spacing: DS.space1) {
                    Text("Disponível")
                        .font(DS.caption)
                        .foregroundStyle(muted)
                    Text(money(available, hidden: hideValues))
                        .font(DS.value)
                        .monospacedDigit()
                        .foregroundStyle(available < 0 && !hideValues
                                         ? Theme.dangerText
                                         : Color.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel(available < 0
                            ? "Limite disponível negativo: \(money(available, hidden: hideValues))"
                            : "Limite disponível: \(money(available, hidden: hideValues))")
                }
            }

            VStack(alignment: .leading, spacing: DS.space2) {
                ThinProgressBar(
                    fraction: usage,
                    color: available < 0
                        ? Theme.dangerText
                        : Theme.vividGreen,
                    hidden: hideValues,
                    trackColor: Color.white.opacity(0.18))
                HStack(spacing: DS.space2) {
                    Text("Uso \(usagePercent)%")
                    Spacer(minLength: DS.space2)
                    Text("Limite \(money(card.limit, hidden: hideValues))")
                }
                .font(DS.caption)
                .foregroundStyle(muted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 0)

            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: DS.hairline)
                .accessibilityHidden(true)

            HStack(spacing: DS.space4) {
                Label("Vence dia \(card.dueDay)", systemImage: "calendar.badge.clock")
                // Rótulo sempre presente (invisível sem fechamento):
                // o rodapé não muda de largura entre cartões.
                Label("Fecha dia \(card.closingDay)", systemImage: "lock.fill")
                    .opacity(card.hasClosingDay ? 1 : 0)
                    .accessibilityHidden(!card.hasClosingDay)
                Spacer(minLength: DS.space2)
                Button { paying = card } label: {
                    Label("Pagar fatura", systemImage: "checkmark.circle")
                        .font(DS.button)
                        .foregroundStyle(Theme.deepGreen)
                        .padding(.horizontal, DS.space4)
                        .frame(minHeight: DS.buttonHeight)
                        .background(Color.white,
                                    in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                         style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                                       style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(invoice <= 0)
                .opacity(invoice <= 0 ? DS.disabledOpacity : 1)
                .accessibilityLabel("Pagar fatura do cartão \(card.name)")
            }
            .font(DS.caption)
            .foregroundStyle(muted)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        // Altura travada (288 + respiro): mesma fileira, mesmo
        // nível de rodapé, com ou sem dia de fechamento.
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: 288)
        .padding(DS.space6)
        .background(Theme.mainGradient,
                    in: RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .elevation(.floating)
        .accessibilityElement(children: .contain)
    }

    /// "Físico · Visa · •••• 1234" — partes opcionais só se informadas.
    private func cardDetail(_ card: CardConfig) -> String {
        var parts = [card.format.rawValue]
        if let brand = card.brand { parts.append(brand.rawValue) }
        if card.lastDigits.count == 4 { parts.append("•••• \(card.lastDigits)") }
        return parts.joined(separator: " · ")
    }

    // MARK: - Linha de assinatura

    private func subscriptionRow(_ subscription: CardSubscription) -> some View {
        let cardName = cards.first(where: { $0.id == subscription.cardID })?.name
        let status = subscription.isEnded ? "Encerrada"
            : subscription.isActive ? nil : "Pausada"
        let detail = ["Dia \(subscription.billingDay) de cada mês",
                      cardName, subscription.category]
            .compactMap { $0 }.joined(separator: " · ")
        return HStack(alignment: .center, spacing: DS.space3) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                .background(Theme.accentText.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                HStack(spacing: DS.space2) {
                    Text(subscription.name)
                        .itemTitleStyle()
                        .foregroundStyle(subscription.isActive && !subscription.isEnded
                                         ? Color.primary : Theme.secondaryText)
                        .lineLimit(1)
                    if let status {
                        StatusChip(text: status, color: Theme.secondaryText)
                    }
                }
                // Altura do chip reservada: ativa, pausada e
                // encerrada têm a mesma linha.
                .frame(minHeight: 24)
                Text(detail)
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.space2)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(money(subscription.amount, hidden: hideValues))/mês")
                    .itemTitleStyle()
                    .monospacedDigit()
                    .foregroundStyle(subscription.isActive && !subscription.isEnded
                                     ? Color.primary : Theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 0) {
                    if subscription.isEnded {
                        // Espaço do pausar reservado: editar/excluir
                        // não deslocam na assinatura encerrada.
                        Color.clear
                            .frame(width: DS.iconButtonSize,
                                   height: DS.iconButtonSize)
                            .accessibilityHidden(true)
                    } else {
                        Button { togglePause(subscription) } label: {
                            Image(systemName: subscription.isActive
                                  ? "pause.circle" : "play.circle")
                                .iconActionStyle()
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityLabel(subscription.isActive
                            ? "Pausar assinatura \(subscription.name)"
                            : "Reativar assinatura \(subscription.name)")
                    }
                    Button { editingSubscription = subscription } label: {
                        Image(systemName: "pencil").iconActionStyle()
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityLabel("Editar assinatura \(subscription.name)")
                    TrashDeleteButton(
                        label: "Excluir assinatura \(subscription.name)") {
                        deletingSubscription = subscription
                    }
                }
            }
        }
        .padding(.vertical, DS.space2)
        .frame(minHeight: 80)
        .accessibilityElement(children: .contain)
    }

    private func purchaseRow(_ purchase: CardPurchase) -> some View {
        let cardName = cards.first(where: { $0.id == purchase.cardID })?.name
            ?? (purchase.cardID == nil ? cards.first?.name : nil)
        let detail = purchase.isSubscriptionCharge
            ? (purchase.isFinished ? "Assinatura · quitada" : "Assinatura · cobrança do mês")
            : purchase.isFinished
            ? "Quitado · \(purchase.installments)x de \(money(purchase.installmentValue, hidden: hideValues))"
            : "Parcela \(purchase.paidInstallments + 1) de \(purchase.installments) · \(money(purchase.installmentValue, hidden: hideValues))/mês"
        return HStack(alignment: .center, spacing: DS.space3) {
            Image(systemName: purchase.isFinished ? "checkmark.circle.fill"
                  : purchase.isSubscriptionCharge ? "arrow.triangle.2.circlepath"
                  : "bag.fill")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .frame(width: DS.iconTileSize, height: DS.iconTileSize)
                .background(Theme.accentText.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(purchase.desc)
                    .itemTitleStyle()
                    .foregroundStyle(purchase.isFinished
                                     ? Theme.secondaryText : Color.primary)
                    .lineLimit(1)
                Text(cardName.map { "\(detail) · \($0)" } ?? detail)
                    .captionStyle()
                    .lineLimit(1)
                ThinProgressBar(
                    fraction: Double(purchase.paidInstallments)
                        / Double(max(purchase.installments, 1)),
                    color: Theme.accentText)
                    .padding(.top, DS.space1)
            }
            Spacer(minLength: DS.space2)
            VStack(alignment: .trailing, spacing: 0) {
                Text(money(purchase.totalAmount, hidden: hideValues))
                    .itemTitleStyle()
                    .monospacedDigit()
                    .foregroundStyle(purchase.isFinished
                                     ? Theme.secondaryText : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(purchase.purchaseDate.shortText)
                    .captionStyle()
                    .lineLimit(1)
                HStack(spacing: 0) {
                    Button {
                        // Cobrança de assinatura se edita na assinatura.
                        if let subID = purchase.subscriptionID,
                           let sub = subscriptions.first(where: { $0.id == subID }) {
                            editingSubscription = sub
                        } else {
                            editingPurchase = purchase
                        }
                    } label: {
                        Image(systemName: "pencil").iconActionStyle()
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityLabel(purchase.isSubscriptionCharge
                        ? "Editar assinatura \(purchase.desc)"
                        : "Editar compra \(purchase.desc)")
                    TrashDeleteButton(
                        label: "Excluir compra \(purchase.desc)") {
                        if purchase.isSubscriptionCharge {
                            SubscriptionService.deleteCharge(purchase, context: context)
                        } else {
                            context.delete(purchase)
                        }
                    }
                }
            }
        }
        .padding(.vertical, DS.space2)
        .frame(minHeight: 96)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Popup Adicionar/Editar cartão (padrão Adicionar conta)

struct CardFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    let card: CardConfig?

    @State private var name = ""
    @State private var format: CardFormat = .fisico
    @State private var brand: CardBrand?
    @State private var lastDigits = ""
    @State private var limitText = ""
    @State private var dueDay = 10
    @State private var dueDayValid = true
    @State private var hasClosingDay = false
    @State private var closingDay = 1
    @State private var closingDayValid = true
    @FocusState private var focusedField: Field?

    private enum Field { case name, digits, limit }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedLimit: Double? {
        var text = limitText
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
        if text.isEmpty { return 0 }
        if text.contains(",") {
            text = text.replacingOccurrences(of: ".", with: "")
                       .replacingOccurrences(of: ",", with: ".")
        }
        return Double(text)
    }

    private var digitsValid: Bool {
        lastDigits.isEmpty || lastDigits.count == 4
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && (parsedLimit ?? 0) > 0 && digitsValid
            && dueDayValid && (!hasClosingDay || closingDayValid)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    nameField
                    formatSelector
                    brandSelector
                    digitsField
                    limitField
                    dayRow(label: "Vencimento", icon: "calendar.badge.clock",
                           day: $dueDay, isValid: $dueDayValid)
                    closingField
                }
                .appCard()
                .padding(.horizontal, DS.space6)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 760)
        #endif
        .onAppear(perform: loadValues)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .name
        }
    }

    private var header: some View {
        SheetHeader(title: card == nil ? "Adicionar cartão" : "Editar cartão",
                    subtitle: trimmedName.isEmpty ? format.rawValue
                        : "\(format.rawValue) · \(trimmedName)",
                    eyebrow: "Cartões",
                    leading: AnyView(InstitutionBadge(
                        name: trimmedName, type: .corrente, size: 52)),
                    showsClose: false) { dismiss() }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Nome do banco")
            HStack(spacing: DS.space3) {
                TextField("Ex.: Itaú, Inter, Nubank", text: $name)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .limit }
                    .accessibilityLabel("Nome do banco")
                Button { name = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: DS.iconButtonSize,
                               height: DS.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .opacity(name.isEmpty ? 0 : 1)
                .disabled(name.isEmpty)
                .accessibilityLabel("Limpar nome")
                .accessibilityHidden(name.isEmpty)
            }
            .padding(.leading, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .name))
        }
    }

    private var formatSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Formato")
            HStack(spacing: DS.space2) {
                ForEach(CardFormat.allCases) { option in
                    formatCard(option)
                }
            }
        }
    }

    private func formatCard(_ option: CardFormat) -> some View {
        let selected = format == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { format = option }
        } label: {
            HStack(spacing: DS.space2) {
                Image(systemName: option.icon)
                    .font(DS.iconFontL)
                Text(option.rawValue).font(DS.button)
                    .lineLimit(1).minimumScaleFactor(0.85)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFont)
                    .opacity(selected ? 1 : 0.35)
            }
            .foregroundStyle(selected ? Theme.graphite : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: DS.selectorRowHeight)
            .background {
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(Theme.vividGreen)
                          : AnyShapeStyle(Theme.surfaceFill))
            }
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Theme.surfaceStroke, lineWidth: DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Cartão \(option.rawValue.lowercased())")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var brandSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Bandeira (opcional)")
            // Uma linha só: botões compactos de largura igual.
            HStack(spacing: DS.space2) {
                ForEach(CardBrand.allCases) { option in
                    brandChip(option)
                }
            }
        }
    }

    private func brandChip(_ option: CardBrand) -> some View {
        let selected = brand == option
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                brand = selected ? nil : option
            }
        } label: {
            Text(option.shortName)
                .font(DS.chip)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(selected ? Theme.graphite : Color.primary)
                .shadow(color: selected ? Color.black.opacity(0.25) : .clear,
                        radius: 1, y: 0.5)
                .padding(.horizontal, DS.space1)
                .frame(maxWidth: .infinity)
                .frame(height: DS.buttonHeight)
                .background {
                    Capsule()
                        .fill(selected
                              ? AnyShapeStyle(option.selectedGradient)
                              : AnyShapeStyle(Theme.surfaceFill))
                }
                .overlay(
                    Capsule().strokeBorder(selected ? Color.clear : Theme.surfaceStroke,
                                           lineWidth: DS.hairline)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Bandeira \(option.rawValue)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var digitsField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("4 últimos dígitos (opcional)")
            HStack(spacing: DS.space2) {
                Text("••••")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField("Ex.: 1234", text: $lastDigits)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .digits)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .limit }
                    .accessibilityLabel("4 últimos dígitos do cartão")
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .onChange(of: lastDigits) { _, newValue in
                        let filtered = String(newValue.filter(\.isNumber).prefix(4))
                        if filtered != newValue { lastDigits = filtered }
                    }
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .digits))
            // Altura reservada: o erro não move o restante do formulário.
            Text(digitsValid ? " " : "Informe os 4 dígitos ou deixe vazio.")
                .font(DS.caption)
                .foregroundStyle(Theme.dangerText)
                .frame(height: DS.space4, alignment: .leading)
        }
    }

    private var limitField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Limite")
            HStack(spacing: DS.space2) {
                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                TextField("0,00", text: $limitText)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .limit)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityLabel("Limite em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .limit))
            Text(parsedLimit == nil
                 ? "Valor inválido. Use vírgula nos centavos." : " ")
                .font(DS.caption)
                .foregroundStyle(Theme.dangerText)
                .frame(height: DS.space4, alignment: .leading)
        }
    }

    private func dayRow(label: String, icon: String,
                        day: Binding<Int>, isValid: Binding<Bool>) -> some View {
        DayField(label: label, icon: icon, day: day, isValid: isValid)
    }

    private var closingField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            HStack(spacing: DS.space4) {
                Image(systemName: "lock.fill")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text("Fechamento da fatura").itemTitleStyle()
                    Text("Opcional.")
                        .captionStyle()
                }
                Spacer(minLength: DS.space2)
                Toggle("Sei o dia de fechamento", isOn: $hasClosingDay)
                    .labelsHidden()
                    .tint(Theme.vividGreen)
                    .accessibilityLabel("Sei o dia de fechamento")
            }
            .frame(minHeight: DS.buttonHeight)

            // Altura reservada: ligar/desligar não move o restante.
            Group {
                if hasClosingDay {
                    dayRow(label: "Dia de fechamento", icon: "calendar",
                           day: $closingDay, isValid: $closingDayValid)
                } else {
                    Color.clear
                        .frame(height: DayField.height)
                }
            }
            .frame(height: DayField.height)
        }
    }

    private var footerButtons: some View {
        SheetFooter(primaryTitle: card == nil ? "Adicionar cartão"
                        : "Salvar alterações",
                    primaryDisabled: !canSave,
                    onCancel: { dismiss() },
                    onPrimary: { save() })
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(DS.chip)
            .tracking(0.8)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHidden(true)
    }



    private func fieldBorder(isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
            .strokeBorder(isFocused ? Theme.vividGreen : Theme.surfaceStroke,
                          lineWidth: isFocused ? DS.focusRing : DS.hairline)
    }

    private func loadValues() {
        guard let card else { return }
        name = card.name
        format = card.format
        brand = card.brand
        lastDigits = card.lastDigits
        limitText = String(format: "%.2f", card.limit)
            .replacingOccurrences(of: ".", with: ",")
        dueDay = card.dueDay
        hasClosingDay = card.hasClosingDay
        closingDay = card.closingDay
    }

    private func save() {
        guard canSave, let limit = parsedLimit else { return }
        if let card {
            card.name = trimmedName
            card.formatRaw = format.rawValue
            card.brandRaw = brand?.rawValue ?? ""
            card.lastDigits = lastDigits
            card.limit = limit
            card.dueDay = dueDay
            card.hasClosingDay = hasClosingDay
            card.closingDay = closingDay
        } else {
            context.insert(CardConfig(name: trimmedName, limit: limit,
                                      closingDay: closingDay, dueDay: dueDay,
                                      hasClosingDay: hasClosingDay,
                                      format: format, lastDigits: lastDigits,
                                      brand: brand))
        }
        dismiss()
    }
}

// MARK: - Popup Adicionar/Editar compra (padrão atual do app)

struct CardPurchaseFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    let purchase: CardPurchase?
    let cards: [CardConfig]

    @State private var desc = ""
    @State private var amountText = ""
    @State private var installments = 1
    @State private var installmentsText = "1"
    @State private var date = Date()
    @State private var cardID: UUID?
    @FocusState private var focusedField: Field?

    private enum Field { case desc, amount, installments }

    private var trimmedDesc: String {
        desc.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedAmount: Double? {
        var text = amountText
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
        if text.isEmpty { return 0 }
        if text.contains(",") {
            text = text.replacingOccurrences(of: ".", with: "")
                       .replacingOccurrences(of: ",", with: ".")
        }
        return Double(text)
    }

    private var parsedInstallments: Int? {
        guard let value = Int(installmentsText),
              (1...48).contains(value) else { return nil }
        return value
    }

    private var canSave: Bool {
        (parsedAmount ?? 0) > 0 && parsedInstallments != nil && !cards.isEmpty
    }

    private var selectedCard: CardConfig? {
        cards.first(where: { $0.id == cardID }) ?? cards.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    descField
                    cardSelector
                    amountField
                    installmentsField
                    DateField(label: "Data da compra", date: $date)
                    summaryRow
                }
                .appCard()
                .padding(.horizontal, DS.space6)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 720)
        #endif
        .onAppear(perform: loadValues)
        .task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            focusedField = .desc
        }
    }

    private var header: some View {
        SheetHeader(title: purchase == nil ? "Adicionar compra"
                        : "Editar compra",
                    subtitle: selectedCard.map { "Cartão \($0.name)" }
                        ?? "Compra parcelada",
                    eyebrow: "Cartões", icon: "bag.fill",
                    showsClose: false) { dismiss() }
    }

    private var descField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Descrição")
            HStack(spacing: DS.space4) {
                Image(systemName: "bag.fill")
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                TextField("Ex.: Geladeira, celular, passagem", text: $desc)
                    .font(DS.body)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .desc)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .amount }
                    .accessibilityLabel("Descrição da compra")
                Button { desc = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: DS.iconButtonSize,
                               height: DS.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .opacity(desc.isEmpty ? 0 : 1)
                .disabled(desc.isEmpty)
                .accessibilityLabel("Limpar descrição")
                .accessibilityHidden(desc.isEmpty)
            }
            .padding(.leading, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .desc))
        }
    }

    private var amountField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Valor total")
            HStack(spacing: DS.space2) {
                Text("R$")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                TextField("0,00", text: $amountText)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .amount)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityLabel("Valor total em reais")
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
            }
            .padding(.horizontal, DS.space4)
            .frame(minHeight: DS.fieldHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(fieldBorder(isFocused: focusedField == .amount))
            // Altura reservada: o erro não move o restante do formulário.
            Text(parsedAmount == nil
                 ? "Valor inválido. Use vírgula nos centavos." : " ")
                .font(DS.caption)
                .foregroundStyle(Theme.dangerText)
                .frame(height: DS.space4, alignment: .leading)
        }
    }

    private var installmentsField: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Parcelas")
            HStack(spacing: DS.space4) {
                Button {
                    setInstallments(max(installments - 1, 1))
                } label: {
                    Image(systemName: "minus")
                        .iconActionStyle()
                        .background(Theme.surfaceFill, in: Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled((parsedInstallments ?? installments) <= 1)
                .accessibilityLabel("Reduzir parcelas")

                HStack(spacing: DS.space1) {
                    TextField("1", text: $installmentsText)
                        .font(DS.value)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .textFieldStyle(.plain)
                        .focused($focusedField, equals: .installments)
                        .submitLabel(.done)
                        .accessibilityLabel("Número de parcelas, de 1 a 48")
                        .accessibilityValue(parsedInstallments.map { "\($0) parcelas" }
                                            ?? "Valor inválido")
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .onChange(of: installmentsText) { _, newValue in
                            let filtered = String(newValue.filter(\.isNumber).prefix(2))
                            if filtered != newValue {
                                installmentsText = filtered
                                return
                            }
                            if let value = parsedInstallments {
                                installments = value
                            }
                        }
                    Text("x")
                        .font(DS.value)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, DS.space2)
                .frame(width: 92, height: 56)
                .background(Theme.surfaceFill,
                            in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                 style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusM,
                                     style: .continuous)
                        .strokeBorder(parsedInstallments == nil
                                      ? Theme.dangerText
                                      : focusedField == .installments
                                      ? Theme.accentText : Theme.surfaceStroke,
                                      lineWidth: focusedField == .installments
                                      || parsedInstallments == nil
                                      ? DS.focusRing : DS.hairline)
                )

                Button {
                    setInstallments(min(installments + 1, 48))
                } label: {
                    Image(systemName: "plus")
                        .iconActionStyle()
                        .background(Theme.surfaceFill, in: Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled((parsedInstallments ?? installments) >= 48)
                .accessibilityLabel("Aumentar parcelas")

                Spacer(minLength: DS.space2)
                VStack(alignment: .trailing, spacing: DS.space1) {
                    Text("Por mês").captionStyle()
                    Text(monthlyInstallmentText)
                        .font(DS.secondary.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: 104, alignment: .trailing)
            }
            .frame(minHeight: DS.selectorRowHeight)
            // Altura reservada: o erro não move o restante do formulário.
            Text(parsedInstallments == nil
                 ? "Informe de 1 a 48 parcelas." : " ")
                .font(DS.caption)
                .foregroundStyle(Theme.dangerText)
                .frame(height: DS.space4, alignment: .leading)
        }
    }

    private var monthlyInstallmentText: String {
        guard let amount = parsedAmount, amount > 0,
              let count = parsedInstallments else { return "—" }
        return money(amount / Double(count), hidden: false)
    }

    private func setInstallments(_ value: Int) {
        installments = min(max(value, 1), 48)
        installmentsText = "\(installments)"
    }

    @ViewBuilder
    private var cardSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            fieldLabel("Cartão")
            if cards.count > 1 {
                VStack(spacing: DS.space2) {
                    ForEach(cards) { card in
                        cardOption(card)
                    }
                }
            } else if let card = cards.first {
                cardOption(card)
            }
        }
    }

    private func cardOption(_ card: CardConfig) -> some View {
        let selected = selectedCard?.id == card.id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { cardID = card.id }
        } label: {
            HStack(spacing: DS.space3) {
                InstitutionBadge(name: card.name, type: .corrente, size: 36)
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(card.name).itemTitleStyle().lineLimit(1)
                    Text(card.lastDigits.count == 4
                         ? "\(card.format.rawValue) · •••• \(card.lastDigits)"
                         : card.format.rawValue)
                        .captionStyle()
                        .lineLimit(1)
                }
                Spacer(minLength: DS.space2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFontL)
                    .foregroundStyle(selected ? Theme.accentText
                                              : Theme.secondaryText)
                    .opacity(selected ? 1 : 0.4)
            }
            .padding(.horizontal, DS.space4)
            .frame(height: DS.selectorRowHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Theme.vividGreen : Theme.surfaceStroke,
                                  lineWidth: selected ? DS.focusRing : DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM,
                                           style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Cartão \(card.name)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var summaryRow: some View {
        HStack(spacing: DS.space3) {
            Image(systemName: "calendar.badge.clock")
                .font(DS.iconFont)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(summaryText)
                .font(DS.secondary.weight(.semibold))
                .lineLimit(2)
                .frame(minHeight: 40, alignment: .leading)
            Spacer(minLength: DS.space2)
        }
        .padding(DS.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentText.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
    }

    private var summaryText: String {
        guard let count = parsedInstallments else {
            return "Informe de 1 a 48 parcelas."
        }
        guard let amount = parsedAmount, amount > 0 else {
            return "Informe o valor para ver a parcela mensal."
        }
        if count == 1 {
            return "À vista no cartão: \(money(amount, hidden: false))."
        }
        return "\(count)x de \(money(amount / Double(count), hidden: false)) por mês."
    }

    private var footerButtons: some View {
        SheetFooter(primaryTitle: purchase == nil ? "Adicionar compra"
                        : "Salvar alterações",
                    primaryDisabled: !canSave,
                    onCancel: { dismiss() },
                    onPrimary: { save() })
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(DS.chip)
            .tracking(0.8)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityHidden(true)
    }



    private func fieldBorder(isFocused: Bool) -> some View {
        RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
            .strokeBorder(isFocused ? Theme.vividGreen : Theme.surfaceStroke,
                          lineWidth: isFocused ? DS.focusRing : DS.hairline)
    }

    private func loadValues() {
        if let purchase {
            desc = purchase.desc
            amountText = String(format: "%.2f", purchase.totalAmount)
                .replacingOccurrences(of: ".", with: ",")
            installments = min(max(purchase.installments, 1), 48)
            installmentsText = "\(installments)"
            date = purchase.purchaseDate
            cardID = purchase.cardID ?? cards.first?.id
        } else {
            cardID = cards.first?.id
        }
    }

    private func save() {
        guard canSave, let amount = parsedAmount,
              let count = parsedInstallments else { return }
        installments = count
        let chosen = cardID ?? cards.first?.id
        let name = trimmedDesc.isEmpty ? "Compra no cartão" : trimmedDesc
        if let purchase {
            purchase.desc = name
            purchase.totalAmount = amount
            purchase.installments = installments
            purchase.purchaseDate = date
            purchase.cardID = chosen
        } else {
            context.insert(CardPurchase(
                desc: name, totalAmount: amount,
                installments: installments,
                purchaseDate: date, cardID: chosen))
        }
        dismiss()
    }
}

// MARK: - Popup Adicionar/Editar assinatura

struct SubscriptionFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let subscription: CardSubscription?
    let cards: [CardConfig]

    @State private var name = ""
    @State private var amountText = ""
    @State private var billingDay = 10
    @State private var billingDayValid = true
    @State private var category = "Assinaturas"
    @State private var cardID: UUID?
    @State private var isActive = true
    @State private var startDate = Date()
    @State private var hasEndDate = false
    @State private var endDate = Date()
    @State private var loaded = false

    private var amount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && amount > 0 && billingDayValid && cardID != nil
            && (!hasEndDate || endDate >= startDate)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: subscription == nil
                            ? "Adicionar assinatura" : "Editar assinatura",
                        subtitle: "Cobrança mensal no cartão",
                        eyebrow: "Cartões",
                        icon: "arrow.triangle.2.circlepath",
                        showsClose: false) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    GroupedCard {
                        FieldRow(label: "Nome",
                                 placeholder: "Ex.: Netflix",
                                 text: $name)
                        FieldRow(label: "Valor por mês (R$)",
                                 placeholder: "Ex.: 39,90",
                                 text: $amountText, decimal: true)
                        FormRow(label: "Cartão") {
                            Picker("Cartão", selection: $cardID) {
                                ForEach(cards) { card in
                                    Text(card.name).tag(UUID?.some(card.id))
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            // Texto em cor primária legível nos
                            // dois temas; verde só no acento.
                            .tint(Color.primary)
                        }
                        FormRow(label: "Categoria") {
                            Picker("Categoria", selection: $category) {
                                ForEach(expenseCategories, id: \.self) {
                                    Text($0).tag($0)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            // Texto em cor primária legível nos
                            // dois temas; verde só no acento.
                            .tint(Color.primary)
                        }
                    }

                    DayField(label: "Dia da cobrança",
                             icon: "arrow.triangle.2.circlepath",
                             day: $billingDay, isValid: $billingDayValid)

                    GroupedCard {
                        DateField(label: "Início", date: $startDate)
                        FormRow(label: "Tem data de fim") {
                            Toggle("Tem data de fim", isOn: $hasEndDate)
                                .labelsHidden()
                                .tint(Theme.vividGreen)
                        }
                        // Linha sempre presente: ligar/desligar não
                        // desloca "Ativa" nem o restante do popup.
                        DateField(label: "Fim", date: $endDate)
                            .opacity(hasEndDate ? 1 : DS.disabledOpacity)
                            .disabled(!hasEndDate)
                            .accessibilityHidden(!hasEndDate)
                        FormRow(label: "Ativa") {
                            Toggle("Ativa", isOn: $isActive)
                                .labelsHidden()
                                .tint(Theme.vividGreen)
                        }
                    }

                    Text("A cobrança do mês entra sozinha na fatura e no extrato. Pausar para as próximas; as já geradas ficam.")
                        .captionStyle()
                }
                .padding(.horizontal, DS.space6)
                .padding(.top, DS.space2)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .sheetSurface()
        .safeAreaInset(edge: .bottom) {
            SheetFooter(primaryTitle: subscription == nil
                            ? "Adicionar assinatura" : "Salvar alterações",
                        primaryDisabled: !canSave,
                        onCancel: { dismiss() },
                        onPrimary: { save() })
        }
        .onAppear { loadValues() }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 680)
        #endif
    }

    private func loadValues() {
        guard !loaded else { return }
        loaded = true
        if let subscription {
            name = subscription.name
            amountText = String(format: "%.2f", subscription.amount)
                .replacingOccurrences(of: ".", with: ",")
            billingDay = subscription.billingDay
            category = subscription.category
            cardID = subscription.cardID ?? cards.first?.id
            isActive = subscription.isActive
            startDate = subscription.startDate
            hasEndDate = subscription.endDate != nil
            endDate = subscription.endDate ?? Date()
        } else {
            cardID = cards.first?.id
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let subscription {
            let wasActive = subscription.isActive
            subscription.name = trimmed
            subscription.amount = amount
            subscription.billingDay = min(max(billingDay, 1), 31)
            subscription.category = category
            subscription.cardID = cardID
            subscription.isActive = isActive
            subscription.startDate = startDate
            subscription.endDate = hasEndDate ? endDate : nil
            SubscriptionService.syncCurrentCharge(of: subscription,
                                                  context: context)
            if isActive && !wasActive {
                let key = SubscriptionService.currentMonthKey
                let exists = (try? context.fetch(
                    FetchDescriptor<CardPurchase>()))?.contains {
                    $0.subscriptionID == subscription.id
                        && $0.subscriptionMonthKey == key
                } ?? false
                if !exists { subscription.lastGeneratedMonthKey = "" }
            }
            if isActive {
                SubscriptionService.generateCurrentMonth(context: context)
            }
        } else {
            let sub = CardSubscription(
                name: trimmed, amount: amount, billingDay: billingDay,
                category: category, cardID: cardID, isActive: isActive,
                startDate: startDate, endDate: hasEndDate ? endDate : nil)
            context.insert(sub)
            if isActive {
                SubscriptionService.generateCurrentMonth(context: context)
            }
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - Pagar fatura (por cartão)

struct PayInvoiceView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let card: CardConfig
    let purchases: [CardPurchase]
    let accounts: [Account]
    @State private var accountID: UUID?

    private var invoice: Double { Calc.currentInvoice(purchases: purchases) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: DS.space6) {
                    invoiceCard
                    accountSelector
                    Text("Uma parcela de cada compra ativa deste cartão sai da conta escolhida.")
                        .captionStyle()
                }
                .padding(.horizontal, DS.space6)
                .padding(.bottom, DS.space6)
                .frame(maxWidth: DS.sheetContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            footerButtons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheetSurface()
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 640)
        #endif
        .onAppear {
            accountID = accounts.first(where: \.isMain)?.id ?? accounts.first?.id
        }
    }

    private var header: some View {
        SheetHeader(title: "Pagar fatura",
                    subtitle: card.name,
                    eyebrow: "Cartões",
                    leading: AnyView(InstitutionBadge(
                        name: card.name, type: .corrente, size: 52)),
                    showsClose: false) { dismiss() }
    }

    private var invoiceCard: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            HStack(spacing: DS.space2) {
                Capsule()
                    .fill(Theme.vividGreen)
                    .frame(width: DS.space8, height: DS.space1)
                    .accessibilityHidden(true)
                Text("FATURA ATUAL")
                    .font(DS.chip)
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            Text(money(invoice, hidden: false))
                .valueStyle(large: true)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Label("Vence dia \(card.dueDay)", systemImage: "calendar.badge.clock")
                .font(DS.caption)
                .foregroundStyle(Color.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.space6)
        .background(Theme.mainGradient,
                    in: RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.radiusL, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
        )
        .accessibilityElement(children: .combine)
    }

    private var accountSelector: some View {
        VStack(alignment: .leading, spacing: DS.space2) {
            Text("CONTA DE PAGAMENTO")
                .font(DS.chip)
                .tracking(0.8)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
            VStack(spacing: DS.space2) {
                accountOption(id: nil, name: "Sem conta", detail: nil)
                ForEach(accounts) { account in
                    accountOption(id: account.id, name: account.name,
                                  detail: account.type.rawValue)
                }
            }
        }
    }

    private func accountOption(id: UUID?, name: String, detail: String?) -> some View {
        let selected = accountID == id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { accountID = id }
        } label: {
            HStack(spacing: DS.space3) {
                if let id, let account = accounts.first(where: { $0.id == id }) {
                    InstitutionBadge(account: account, size: 36)
                } else {
                    Image(systemName: "minus.circle")
                        .font(DS.iconFontL)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 36, height: 36)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: DS.space1) {
                    Text(name).itemTitleStyle().lineLimit(1)
                    Text(detail ?? " ").captionStyle().lineLimit(1)
                        .accessibilityHidden(detail == nil)
                }
                Spacer(minLength: DS.space2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(DS.iconFontL)
                    .foregroundStyle(selected ? Theme.accentText : Theme.secondaryText)
                    .opacity(selected ? 1 : 0.4)
            }
            .padding(.horizontal, DS.space4)
            .frame(height: DS.selectorRowHeight)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous)
                    .strokeBorder(selected ? Theme.vividGreen : Theme.surfaceStroke,
                                  lineWidth: selected ? DS.focusRing : DS.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.radiusM, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Conta \(name)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var footerButtons: some View {
        SheetFooter(primaryTitle: "Confirmar pagamento",
                    primaryDisabled: invoice <= 0,
                    onCancel: { dismiss() },
                    onPrimary: { confirmPayment() })
    }

    private func confirmPayment() {
        // Assinatura já entrou no extrato como despesa da categoria
        // na cobrança do mês. No pagamento, a parte dela sai da
        // conta como transferência (sem conta de destino), para o
        // saldo cair pela fatura inteira sem contar a despesa de
        // novo. O restante vira despesa "Dívidas", como antes.
        var subscriptionPart = 0.0
        var otherPart = 0.0
        for purchase in purchases where !purchase.isFinished {
            if purchase.isSubscriptionCharge {
                subscriptionPart += purchase.installmentValue
            } else {
                otherPart += purchase.installmentValue
            }
            purchase.paidInstallments += 1
        }
        if otherPart > 0 {
            context.insert(FinanceTransaction(
                kind: .despesa, desc: "Fatura \(card.name)",
                amount: otherPart, category: "Dívidas",
                accountID: accountID))
        }
        if subscriptionPart > 0 {
            context.insert(FinanceTransaction(
                kind: .transferencia, desc: "Fatura \(card.name) · assinaturas",
                amount: subscriptionPart, category: "Assinaturas",
                accountID: accountID, toAccountID: nil))
        }
        dismiss()
    }
}

// MARK: - Cores da bandeira

private extension CardBrand {
    /// Cor padrão da bandeira, só no estado selecionado e no ponto
    /// do card. Sem asset de marca: cor + nome.
    var selectedGradient: LinearGradient {
        let colors: [Color]
        switch self {
        case .visa:
            colors = [Color(red: 0.10, green: 0.12, blue: 0.44),
                      Color(red: 0.15, green: 0.35, blue: 0.75)]
        case .mastercard:
            colors = [Color(red: 0.80, green: 0.05, blue: 0.10),
                      Color(red: 0.92, green: 0.45, blue: 0.08)]
        case .elo:
            colors = [Color(red: 0.04, green: 0.30, blue: 0.63),
                      Color(red: 0.85, green: 0.62, blue: 0.05)]
        case .amex:
            colors = [Color(red: 0.02, green: 0.40, blue: 0.65),
                      Color(red: 0.10, green: 0.55, blue: 0.72)]
        case .outra:
            return Theme.mainGradient
        }
        return LinearGradient(colors: colors,
                              startPoint: .leading, endPoint: .trailing)
    }
}
