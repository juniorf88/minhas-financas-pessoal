import SwiftUI

// MARK: - Liquid Glass (iOS 26 / macOS Tahoe) com fallback
//
// Decisão: deployment target iOS 17 / macOS 14 para rodar também em
// aparelhos anteriores; onde o sistema é 26+, usamos as APIs reais de
// Liquid Glass (glassEffect, GlassEffectContainer, .glass/.glassProminent).
// Nas versões anteriores, caímos para materiais translúcidos equivalentes
// (.ultraThinMaterial) e botões padrão — sem mudar o layout.
//
// Seguindo as Human Interface Guidelines: vidro é camada de navegação e
// controles que flutuam sobre o conteúdo (barras, botões flutuantes,
// pílulas), nunca empilhado vidro sobre vidro; cartões de conteúdo usam
// material translúcido leve sobre o gradiente de fundo, mantendo contraste.

extension View {
    /// Cartão de conteúdo. No tema claro, vidro/material translúcido.
    /// No escuro, grafite sólido sobre preto profundo: o vidro regular
    /// clareava o fundo e lavava os textos (pedido do Junior: "o preto
    /// não parece preto e alguns textos estão ruins de ler").
    func glassCard(cornerRadius: CGFloat = DS.cardRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }

    /// Controle flutuante em pílula/círculo com vidro interativo e tinta verde.
    @ViewBuilder
    func glassPill(tinted: Bool = false) -> some View {
        if #available(iOS 26, macOS 26, *) {
            if tinted {
                self.glassEffect(.regular.tint(Theme.deepGreen).interactive(), in: .capsule)
            } else {
                self.glassEffect(.regular.interactive(), in: .capsule)
            }
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
        }
    }

    /// Fundo da tela: claro com gradiente sutil verde/areia; escuro em
    /// preto profundo de verdade, com um respiro verde mínimo no topo.
    func appBackground() -> some View {
        modifier(AppBackgroundModifier())
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = DS.cardRadius
    @Environment(\.colorScheme) private var colorScheme

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        // Redesign 30/12/2026: card de conteúdo é superfície sólida
        // (branco levemente translúcido no claro, grafite #171719 no
        // escuro sobre preto verdadeiro), hairline e elevação sutil.
        // Vidro fica só nos controles flutuantes (glassPill/toolbar):
        // o vidro lavado nos cards apagava hierarquia e contraste.
        if colorScheme == .dark {
            content
                .background(Theme.darkCard, in: shape)
                .overlay(shape.strokeBorder(Theme.darkCardStroke,
                                            lineWidth: DS.hairline))
        } else {
            content
                .background(Color.white.opacity(0.94), in: shape)
                .overlay(shape.strokeBorder(Color.primary.opacity(0.07),
                                            lineWidth: DS.hairline))
                .shadow(color: Color.black.opacity(0.06), radius: 16, y: 4)
        }
    }
}

struct AppBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                (colorScheme == .dark ? Theme.trueBlack : Theme.sand)
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Theme.deepGreen.opacity(0.18), Color.clear, Color.clear]
                        : [Theme.deepGreen.opacity(0.06), Color.clear,
                           Theme.graphite.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .ignoresSafeArea()
        }
    }
}

/// Botão primário/secundário: sistema único em AppButtonStyle (abaixo).
extension View {
    func primaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .primary)) }
    func secondaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .secondary)) }
}

/// Agrupa elementos de vidro vizinhos (GlassEffectContainer no 26+).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

// MARK: - Sistema de design (padronização visual)
//
// Fonte única de verdade para espaçamentos, raios, tipografia e
// componentes repetidos. Nenhuma tela deve inventar padding, fonte de
// título ou estilo de botão próprios: tudo passa por aqui.

enum DS {
    // Espaçamento: escala estrita 4/8/12/16/24/32/48, sem exceções
    // de respiro óptico. Tamanhos de conteúdo fixo aprovados (altura
    // do hero/dashboard, donut) são dimensões, não espaçamento.
    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 16
    static let space6: CGFloat = 24
    static let space8: CGFloat = 32
    static let space12: CGFloat = 48
    // Apelidos semânticos (mesmos valores da escala)
    static let spaceXS = space1
    static let spaceS = space2
    static let spaceM = space4
    static let spaceL = space6
    /// Margem da tela: 16 no iPhone estreito (24 roubaria largura do
    /// conteúdo); telas largas centralizam em maxWidth ~1100.
    static let screenPadding = space4
    /// Respiro interno generoso dos cards de conteúdo (mockup).
    static let cardPadding = space6
    static let cardSpacing = space4
    // Raios: uma família, do menor ao maior
    static let radiusXS: CGFloat = 4    // barras, miniaturas
    static let radiusS: CGFloat = 8     // tiles de ícone, campos internos
    static let radiusM: CGFloat = 12    // botões, campos
    static let radiusL: CGFloat = 20    // cards
    static let sheetRadius: CGFloat = 24
    static let cardRadius = radiusL
    static let buttonRadius = radiusM
    static let chipRadius: CGFloat = 999
    static let iconTileRadius = radiusS
    // Bordas
    static let hairline: CGFloat = 1
    static let focusRing: CGFloat = 2
    // Alvos de toque e tamanhos de controle
    static let buttonHeight: CGFloat = 44
    static let iconButtonSize: CGFloat = 44
    static let fieldHeight: CGFloat = 60
    static let fabSize: CGFloat = 56
    static let iconTileSize: CGFloat = 40
    // Ícones SF Symbols: um peso, três tamanhos. Semibold em tudo,
    // para o ícone ler como parte do texto, não como desenho solto.
    static let iconSize: CGFloat = 17
    static let iconFontS = Font.system(size: 12, weight: .semibold)
    static let iconFont = Font.system(size: iconSize, weight: .semibold)
    static let iconFontL = Font.system(size: 20, weight: .semibold)
    static let iconFontXL = Font.system(size: 24, weight: .semibold)
    // Estados de interação (únicos no app)
    static let pressedOpacity = 0.75
    static let disabledOpacity = 0.45
    static let pressedScale: CGFloat = 0.98
    // Tipografia: escala única sobre Dynamic Type. Tamanhos-base
    // (Large): display 34 · screenTitle 22 · cardTitle 17 ·
    // itemTitle/body/secondary/button 15 · caption/chip 12 · micro 11.
    // Pesos: bold só em título/valor; semibold em item/botão/chip;
    // regular no resto. Line-height via lineSpacing abaixo.
    static let display = Font.largeTitle.weight(.bold)
    static let screenTitle = Font.title.weight(.bold)  // ~28, confiante
    static let cardTitle = Font.headline               // 17 semibold
    static let cardTitleStrong = Font.headline.weight(.bold)
    static let itemTitle = Font.subheadline.weight(.semibold)
    static let body = Font.body
    static let secondary = Font.subheadline
    static let caption = Font.caption
    static let micro = Font.caption2
    static let chip = Font.caption.weight(.semibold)
    static let button = Font.subheadline.weight(.semibold)
    static let value = Font.title3.weight(.bold)
    static let valueLarge = Font.system(size: 38, weight: .bold, design: .rounded)
    /// Saldo dominante do hero da Visão geral (mockup Mac).
    static let valueDisplay = Font.system(size: 48, weight: .bold, design: .rounded)
    /// Entrelinha extra para texto corrido (legenda, ajuda, vazio).
    static let bodyLineSpacing: CGFloat = 4
    static let captionLineSpacing: CGFloat = 2
}

/// Elevação: só dois níveis. Card de conteúdo não flutua (vidro/material
/// já separa); sombra é para o que está acima do conteúdo.
enum Elevation {
    case floating   // botão +, card selecionado sobre o fundo
    case none
}

extension View {
    @ViewBuilder
    func elevation(_ level: Elevation) -> some View {
        switch level {
        case .floating:
            shadow(color: Color.black.opacity(0.24), radius: 16, y: DS.space2)
        case .none:
            self
        }
    }
}

extension View {
    func screenTitleStyle() -> some View { font(DS.screenTitle) }
    func cardTitleStyle() -> some View { font(DS.cardTitle) }
    func itemTitleStyle() -> some View { font(DS.itemTitle) }
    func captionStyle() -> some View {
        font(DS.caption).foregroundStyle(Theme.secondaryText)
    }
    func secondaryStyle() -> some View {
        font(DS.secondary).foregroundStyle(Theme.secondaryText)
    }
    /// Valor monetário/numérico: dígitos monoespaçados (não dança).
    func valueStyle(large: Bool = false) -> some View {
        font(large ? DS.valueLarge : DS.value).monospacedDigit()
    }
    /// Card padrão do app: padding e raio únicos.
    func appCard() -> some View {
        padding(DS.cardPadding).glassCard(cornerRadius: DS.cardRadius)
    }
    /// Botão só de ícone: mesmo tamanho, peso e área de toque sempre.
    func iconActionStyle() -> some View {
        font(DS.iconFont)
            .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
            .contentShape(Rectangle())
    }
}

/// Cabeçalho de tela único: título, subtítulo opcional e ação primária
/// sempre no canto direito, no mesmo estilo.
struct ScreenHeader<Action: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .center, spacing: DS.spaceM) {
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(title).screenTitleStyle()
                    .lineLimit(1).minimumScaleFactor(0.8)
                if let subtitle {
                    Text(subtitle).secondaryStyle().lineLimit(1)
                }
            }
            Spacer(minLength: DS.spaceS)
            action()
        }
        .padding(.bottom, DS.space2)
    }
}

extension ScreenHeader where Action == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Cabeçalho de card/box único: ícone opcional à esquerda, título,
/// subtítulo opcional e ação terciária sempre no canto direito.
struct CardHeader<Action: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var icon: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .center, spacing: DS.space3) {
            if let icon {
                Image(systemName: icon)
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 36, height: 36)
                    .background(colorScheme == .dark
                                ? Theme.accentText.opacity(0.16)
                                : Theme.deepGreen.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: DS.radiusM,
                                                     style: .continuous))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(title).cardTitleStyle().lineLimit(1)
                if let subtitle {
                    Text(subtitle).captionStyle().lineLimit(1)
                }
            }
            Spacer(minLength: DS.spaceS)
            action()
        }
        .frame(height: 44)
    }
}

extension CardHeader where Action == EmptyView {
    init(title: String, icon: String? = nil, subtitle: String? = nil) {
        self.init(title: title, icon: icon, subtitle: subtitle) { EmptyView() }
    }
}

/// Selo/chip único (tipo, principal, status, quitado...).
struct StatusChip: View {
    let text: String
    var icon: String? = nil
    var color: Color = Theme.accentText

    var body: some View {
        HStack(spacing: DS.spaceXS) {
            if let icon {
                Image(systemName: icon).accessibilityHidden(true)
            }
            Text(text)
        }
        .font(DS.chip)
        .foregroundStyle(color)
        .padding(.horizontal, DS.spaceS)
        .padding(.vertical, DS.spaceXS)
        .background(color.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.20),
                                        lineWidth: DS.hairline))
        .lineLimit(1)
    }
}

// MARK: - Métricas e separadores (redesign 30/12/2026)
//
// Hierarquia valor > título > detalhe: rótulo discreto em caixa alta,
// valor grande em negrito com dígitos monoespaçados, detalhe em
// caption. Disponíveis para todas as telas.

/// Bloco de métrica: rótulo, valor e detalhe opcional.
struct MetricBlock: View {
    let label: String
    let value: String
    var detail: String? = nil
    var color: Color = .primary
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: DS.space1) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(value)
                .font(DS.value)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let detail {
                Text(detail).captionStyle().lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rótulo de seção dentro de um card (caixa alta, discreto).
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(DS.caption.weight(.semibold))
            .textCase(.uppercase)
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
    }
}

/// Hairline com recuo inicial, para separar linhas sem peso visual.
struct RowDivider: View {
    var inset: CGFloat = 0
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: DS.hairline)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// Faixa de métricas lado a lado, larguras iguais, sem divisórias.
struct SummaryStrip: View {
    struct Item: Identifiable {
        let id = UUID()
        let label: String
        let value: String
        var detail: String? = nil
        var color: Color = .primary
    }
    let items: [Item]

    var body: some View {
        HStack(alignment: .top, spacing: DS.space4) {
            ForEach(items) { item in
                MetricBlock(label: item.label, value: item.value,
                            detail: item.detail, color: item.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Componentes de formulário e lista agrupada
//
// Únicos no módulo: antes existiam cópias privadas idênticas em
// Forms, InvestmentsView, LoansView e SettingsView, o que gerava
// "Invalid redeclaration" no Xcode. FormSectionLabel é a variante
// de formulário (caixa alta com recuo horizontal); SectionLabel
// acima é a de card.

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.surfaceStroke)
            .frame(height: DS.hairline)
            .accessibilityHidden(true)
    }
}

struct FormSectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(DS.caption.weight(.semibold))
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, DS.space1)
    }
}

struct MetricColumn: View {
    let label: String
    let value: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(label).captionStyle()
            Text(value)
                .itemTitleStyle()
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Card de lista agrupada: linhas separadas por hairline, respiro
/// horizontal de 24pt (mesmo inset do appCard).
struct GroupedCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, DS.space6)
            .glassCard()
    }
}

struct FormRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        HStack(spacing: DS.space3) {
            Text(label).itemTitleStyle()
            Spacer(minLength: DS.space2)
            content()
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space2)
    }
}

struct FieldRow: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var decimal: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            Text(label)
                .font(DS.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            TextField(placeholder, text: $text)
                .font(DS.body)
                .accessibilityLabel(label)
                #if os(iOS)
                .keyboardType(decimal ? .decimalPad : .default)
                #endif
        }
        .frame(minHeight: DS.space12)
        .padding(.vertical, DS.space3)
    }
}

struct SheetHeader: View {
    let title: String
    var subtitle: String? = nil
    var onClose: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: DS.space4) {
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(title).screenTitleStyle()
                if let subtitle {
                    Text(subtitle).secondaryStyle()
                }
            }
            Spacer(minLength: DS.space2)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: DS.iconButtonSize, height: DS.iconButtonSize)
                    .background(Theme.surfaceFill, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar")
        }
        .padding(.horizontal, DS.space6)
        .padding(.top, DS.space6)
        .padding(.bottom, DS.space4)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Botões (sistema único)
//
// Primário: gradiente verde profundo → grafite nos dois temas,
// texto branco (mesmo tom da tela inicial; sem verde neon).
// Secundário: contorno grafite sobre fundo translúcido.
// Terciário: só texto, para ações de cabeçalho de card.
// Destrutivo: vermelho. Todos com altura mínima de 44pt, mesmo raio
// e mesma fonte. Nomenclatura: verbo no infinitivo + objeto
// ("Adicionar conta", "Editar meta", "Pagar fatura") em todo o app.

struct AppButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, tertiary, destructive }
    let kind: Kind
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.button)
            .lineLimit(1)
            .padding(.horizontal, kind == .tertiary ? DS.spaceS : DS.spaceM)
            .frame(minHeight: DS.buttonHeight)
            .foregroundStyle(foreground)
            .background(backgroundStyle, in: RoundedRectangle(
                cornerRadius: DS.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius, style: .continuous)
                    .strokeBorder(border, lineWidth: DS.hairline)
            )
            .shadow(color: kind == .primary
                    ? Color.black.opacity(0.14) : Color.clear,
                    radius: 8, y: 2)
            .opacity(isEnabled ? (configuration.isPressed ? DS.pressedOpacity : 1)
                     : DS.disabledOpacity)
            .scaleEffect(configuration.isPressed && isEnabled ? DS.pressedScale : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: DS.buttonRadius,
                                           style: .continuous))
    }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .secondary: return colorScheme == .dark ? .white : Theme.graphite
        case .tertiary: return Theme.accentText
        case .destructive: return .white
        }
    }

    private var backgroundStyle: AnyShapeStyle {
        switch kind {
        case .primary:
            return AnyShapeStyle(Theme.mainGradient)
        case .secondary:
            return AnyShapeStyle(Theme.surfaceFill)
        case .tertiary:
            return AnyShapeStyle(Color.clear)
        case .destructive:
            return AnyShapeStyle(Theme.dangerText)
        }
    }

    private var border: Color {
        switch kind {
        case .secondary:
            return Theme.secondaryButtonStroke
        default:
            return Color.clear
        }
    }
}

extension View {
    func tertiaryButton() -> some View { buttonStyle(AppButtonStyle(kind: .tertiary)) }
    func destructiveButton() -> some View { buttonStyle(AppButtonStyle(kind: .destructive)) }
}

/// Seletor de mês único (Despesas, Pendências): setas com área de
/// toque de 44pt, mês no centro e atalho "Hoje" fora do mês atual.
struct MonthSelector: View {
    @Binding var monthOffset: Int
    let text: String

    var body: some View {
        HStack(spacing: DS.spaceXS) {
            Button { monthOffset -= 1 } label: {
                Image(systemName: "chevron.left").iconActionStyle()
            }
            .accessibilityLabel("Mês anterior")
            Text(text)
                .font(DS.button)
                .lineLimit(1)
            Button { monthOffset += 1 } label: {
                Image(systemName: "chevron.right").iconActionStyle()
            }
            .accessibilityLabel("Próximo mês")
            if monthOffset != 0 {
                Button("Hoje") { monthOffset = 0 }
                    .tertiaryButton()
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accentText)
    }
}

// MARK: - Data completa e dia do mês
//
// Componentes únicos do design system, usados em todo o app:
// DateField (data completa, abre calendário) e DayField (dia 1–31 de
// cada mês, digitável — pedido do Junior: calendário nesse campo ficou
// estranho, digitar o dia é mais direto).

/// Campo de data completa: toque abre calendário do app em sheet.
struct DateField: View {
    let label: String
    @Binding var date: Date
    @State private var showingCalendar = false

    private var dateText: String {
        date.formatted(.dateTime.day().month(.abbreviated).year()
            .locale(Locale(identifier: "pt_BR")))
    }
    private var fullText: String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()
            .locale(Locale(identifier: "pt_BR")))
    }

    var body: some View {
        Button { showingCalendar = true } label: {
            HStack(spacing: DS.spaceM) {
                Image(systemName: "calendar")
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(label).itemTitleStyle()
                Spacer(minLength: DS.spaceS)
                Text(dateText)
                    .font(DS.button)
                    .foregroundStyle(Theme.accentText)
                Image(systemName: "chevron.down")
                    .font(DS.iconFontS)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: DS.buttonHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label): \(fullText). Toque para abrir o calendário.")
        .sheet(isPresented: $showingCalendar) {
            CalendarSheet(title: label, subtitle: fullText) {
                AppCalendarView(selection: $date) {
                    showingCalendar = false
                }
            }
        }
    }
}


/// Calendário único do app para data completa. Grade fixa de seis
/// semanas: trocar de mês não muda a altura nem empurra o conteúdo.
private struct AppCalendarView: View {
    @Binding var selection: Date
    var onSelect: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var displayedMonth: Date

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "pt_BR")
        calendar.firstWeekday = 1 // domingo
        return calendar
    }

    init(selection: Binding<Date>, onSelect: @escaping () -> Void) {
        _selection = selection
        self.onSelect = onSelect
        let calendar = Calendar(identifier: .gregorian)
        let month = calendar.dateInterval(of: .month,
                                          for: selection.wrappedValue)?.start
            ?? selection.wrappedValue
        _displayedMonth = State(initialValue: month)
    }

    private var monthTitle: String {
        let text = displayedMonth.formatted(
            .dateTime.month(.wide).year()
                .locale(Locale(identifier: "pt_BR")))
        return text.prefix(1).uppercased() + String(text.dropFirst())
    }

    private var gridDates: [Date] {
        guard let interval = calendar.dateInterval(of: .month,
                                                   for: displayedMonth) else {
            return []
        }
        let first = interval.start
        let offset = calendar.component(.weekday, from: first) - 1
        guard let gridStart = calendar.date(byAdding: .day,
                                            value: -offset,
                                            to: first) else { return [] }
        return (0..<42).compactMap {
            calendar.date(byAdding: .day, value: $0, to: gridStart)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceM) {
            monthHeader
            weekdayHeader
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(),
                                                          spacing: DS.spaceXS),
                                     count: 7),
                      spacing: DS.spaceXS) {
                ForEach(gridDates, id: \.self) { date in
                    dayButton(date)
                }
            }
            footer
        }
        .appCard()
    }

    private var monthHeader: some View {
        HStack(alignment: .center, spacing: DS.spaceS) {
            VStack(alignment: .leading, spacing: DS.space1) {
                Text(monthTitle)
                    .font(DS.cardTitle)
                    .lineLimit(1)
                Text("Toque em um dia.")
                    .captionStyle()
                    .lineLimit(1)
            }
            Spacer(minLength: DS.spaceS)
            monthButton(icon: "chevron.left", label: "Mês anterior") {
                moveMonth(by: -1)
            }
            monthButton(icon: "chevron.right", label: "Próximo mês") {
                moveMonth(by: 1)
            }
        }
        .frame(minHeight: DS.iconButtonSize)
    }

    private func monthButton(icon: String, label: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .iconActionStyle()
                .background(Theme.surfaceFill, in: Circle())
                .overlay(Circle().strokeBorder(Theme.surfaceStroke, lineWidth: DS.hairline))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accentText)
        .accessibilityLabel(label)
    }

    private var weekdayHeader: some View {
        HStack(spacing: DS.spaceXS) {
            ForEach(["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"],
                    id: \.self) { day in
                Text(day)
                    .font(DS.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 24)
                    .accessibilityHidden(true)
            }
        }
    }

    private func dayButton(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selection)
        let today = calendar.isDateInToday(date)
        let inMonth = calendar.isDate(date, equalTo: displayedMonth,
                                      toGranularity: .month)
        return Button {
            select(date)
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(DS.body.weight(selected || today ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(selected ? Color.white
                                 : inMonth ? Color.primary
                                 : Theme.secondaryText.opacity(0.55))
                .frame(width: 44, height: 44)
                .background {
                    if selected {
                        Circle().fill(Theme.mainGradient)
                    }
                }
                .overlay {
                    if today && !selected {
                        Circle().strokeBorder(Theme.accentText, lineWidth: DS.focusRing)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(fullDateText(date))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var footer: some View {
        HStack(alignment: .center, spacing: DS.spaceM) {
            Spacer(minLength: DS.spaceS)
            Button("Hoje") {
                select(Date())
            }
            .tertiaryButton()
            .accessibilityLabel("Selecionar hoje")
        }
        .frame(minHeight: DS.buttonHeight)
    }

    private func moveMonth(by value: Int) {
        guard let month = calendar.date(byAdding: .month, value: value,
                                        to: displayedMonth) else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            displayedMonth = calendar.dateInterval(of: .month,
                                                   for: month)?.start ?? month
        }
    }

    private func select(_ date: Date) {
        let time = calendar.dateComponents([.hour, .minute, .second],
                                           from: selection)
        selection = calendar.date(bySettingHour: time.hour ?? 12,
                                  minute: time.minute ?? 0,
                                  second: time.second ?? 0,
                                  of: date) ?? date
        onSelect()
    }

    private func fullDateText(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()
            .locale(Locale(identifier: "pt_BR")))
    }


}

/// Campo de dia do mês (vencimento/fechamento): digitável, 1–31.
/// Valor fora do intervalo mostra erro e marca `isValid` como falso,
/// para o formulário bloquear o salvar. O binding só recebe dia válido.
struct DayField: View {
    let label: String
    var icon: String = "calendar.badge.clock"
    @Binding var day: Int
    /// Opcional: formulário observa para desabilitar o salvar.
    var isValid: Binding<Bool>? = nil

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focused: Bool
    @State private var text = ""
    @State private var touched = false

    /// Altura total do campo (rótulo + caixa + legenda reservada).
    static let height: CGFloat = 110

    private var parsed: Int? {
        guard let value = Int(text), (1...31).contains(value) else { return nil }
        return value
    }
    private var valid: Bool { parsed != nil }
    private var showError: Bool { touched && !valid }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceS) {
            Text(label)
                .font(DS.button)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
            HStack(spacing: DS.spaceS) {
                Image(systemName: icon)
                    .font(DS.iconFont)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text("Dia")
                    .font(DS.value)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField("Ex.: 10", text: $text)
                    .font(DS.value)
                    .monospacedDigit()
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .submitLabel(.done)
                    .accessibilityLabel("\(label), dia do mês, de 1 a 31")
                    .accessibilityValue(valid ? "Dia \(parsed ?? day)" : "Valor inválido")
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .onChange(of: text) { _, newValue in
                        let filtered = String(newValue.filter(\.isNumber).prefix(2))
                        if filtered != newValue { text = filtered; return }
                        touched = true
                        if let value = parsed { day = value }
                        isValid?.wrappedValue = valid
                    }
                    .onChange(of: focused) { _, isFocused in
                        if isFocused { touched = true }
                    }
                Spacer(minLength: 0)
                Text("de cada mês")
                    .font(DS.secondary)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.spaceM)
            .frame(minHeight: 60)
            .background(Theme.surfaceFill,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius,
                                 style: .continuous)
                    .strokeBorder(showError ? Theme.dangerText
                                  : focused ? Theme.accentText : Theme.surfaceStroke,
                                  lineWidth: focused || showError ? 2 : 1)
            )
            // Altura reservada: erro não move o restante do formulário.
            Text(showError
                 ? "Informe um dia de 1 a 31."
                 : "Em meses curtos, vale o último dia do mês.")
                .font(DS.caption)
                .foregroundStyle(showError ? Theme.dangerText : Theme.secondaryText)
                .frame(height: 16, alignment: .leading)
        }
        .frame(height: DayField.height, alignment: .top)
        .onAppear {
            text = "\(day)"
            isValid?.wrappedValue = true
        }
        .onChange(of: day) { _, newDay in
            // Valor carregado pelo formulário (editar): reflete no campo
            // sem apagar o que a pessoa está digitando.
            if Int(text) != newDay && !focused {
                text = "\(newDay)"
                isValid?.wrappedValue = true
            }
        }
    }


}

/// Folha padrão do calendário: título, data atual, fechar e fundo
/// do app. Maior que a folha antiga para leitura e toque confortáveis.
private struct CalendarSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: DS.spaceM) {
            HStack(alignment: .center, spacing: DS.spaceM) {
                VStack(alignment: .leading, spacing: DS.spaceXS) {
                    Text(title).screenTitleStyle()
                    if let subtitle {
                        Text(subtitle)
                            .secondaryStyle()
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: DS.spaceS)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .iconActionStyle()
                        .background(Theme.surfaceFill, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.surfaceStroke,
                                                       lineWidth: DS.hairline))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityLabel("Fechar calendário")
            }
            content()
            Spacer(minLength: 0)
        }
        .padding(DS.spaceL)
        .frame(maxWidth: 540)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appBackground()
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(DS.sheetRadius)
        #endif
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #endif
    }


}


// MARK: - Donut de orçamento (3D / plano)
//
// Efeito recriado em SwiftUI puro a partir do modelo visual pedido
// pelo Junior (anel que deita com profundidade ou fica plano, fatias
// suaves com respiro). Interativo: passar o mouse/trackpad sobre a
// fatia ou a legenda destaca a categoria (fatia avança, outras
// cinza, centro com valor e percentual) e sair limpa; clique/toque
// fixa o destaque e clicar de novo (ou no centro) limpa. Nenhum
// código do modelo foi copiado. Sem som.
// Reduce Motion: sem giro, sem spring e sem entrada em sequência —
// troca de modo e destaque acontecem de forma direta.

struct DonutSlice: Identifiable, Equatable {
    let id: String
    let label: String
    let value: Double
    let color: Color

    static func == (lhs: DonutSlice, rhs: DonutSlice) -> Bool {
        lhs.id == rhs.id && lhs.label == rhs.label && lhs.value == rhs.value
    }
}

struct BudgetDonutView: View {
    let slices: [DonutSlice]
    let total: Double
    let hidden: Bool
    @Binding var is3D: Bool
    /// Tamanho do anel: 176 na tela de Despesas, menor no card da
    /// Visão geral para caber ao lado da legenda na grade.
    var donutSize: CGFloat = 176
    var legendMinWidth: CGFloat = 128
    var legendRowHeight: CGFloat = 40
    var showLegendPercent: Bool = true
    /// Linha sob o total no centro (ex.: "em dezembro"); ao tocar
    /// numa fatia, o percentual do mês ocupa o lugar.
    var centerSubtitle: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Categoria fixada pelo clique/toque (clique de novo limpa).
    @State private var selectedID: String?
    /// Categoria sob o mouse/trackpad (hover): destaca enquanto o
    /// ponteiro está sobre a fatia ou a linha da legenda e limpa ao
    /// sair, sem apagar um destaque fixado pelo clique.
    @State private var hoverID: String?
    @State private var progress: Double = 0
    @State private var spin: Double = 0

    private var ringWidth: CGFloat { donutSize * 0.16 }
    private var depth: CGFloat { donutSize * 0.085 }

    /// Destaque vigente: hover manda enquanto o ponteiro está sobre
    /// o anel/legenda; fora dele, vale o clique fixado.
    private var highlightedID: String? { hoverID ?? selectedID }
    private var selected: DonutSlice? {
        slices.first { $0.id == highlightedID }
    }

    private var signature: String {
        slices.map { "\($0.id):\(Int($0.value.rounded()))" }.joined(separator: "|")
    }

    /// Frações de início/fim de cada fatia (0 no topo, sentido horário).
    private func fractions() -> [(slice: DonutSlice, start: Double, end: Double)] {
        guard total > 0 else { return [] }
        var cursor = 0.0
        return slices.map { slice in
            let share = max(slice.value, 0) / total
            defer { cursor += share }
            return (slice, cursor, cursor + share)
        }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: DS.space3) {
                donut
                legend.frame(minWidth: legendMinWidth)
            }
            VStack(alignment: .center, spacing: DS.spaceM) {
                donut
                legend
            }
        }
        .onAppear { runEntrance() }
        .onChange(of: signature) { _, _ in
            if selectedID != nil,
               !slices.contains(where: { $0.id == selectedID }) {
                selectedID = nil
            }
            if hoverID != nil,
               !slices.contains(where: { $0.id == hoverID }) {
                hoverID = nil
            }
            runEntrance()
        }
        .onChange(of: is3D) { _, _ in
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.85, dampingFraction: 0.82)) {
                spin += 360
            }
            runEntrance()
        }
    }

    // MARK: Anel

    private var donut: some View {
        ZStack {
            ring
                .scaleEffect(x: is3D ? 1.06 : 1, y: is3D ? 0.74 : 1)
                .rotationEffect(.degrees(spin))
                .animation(reduceMotion ? nil
                           : .spring(response: 0.85, dampingFraction: 0.82),
                           value: is3D)
            centerLabel
        }
        .frame(width: donutSize, height: donutSize)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap(at: $0.location) })
        // Hover do mouse/trackpad (Mac e iPad com ponteiro): passar
        // sobre a fatia destaca; sair do anel limpa. No iPhone sem
        // ponteiro nada dispara e o toque segue como antes. O
        // destaque é só cor/posição da fatia dentro do frame fixo,
        // então não há layout shift.
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let location):
                setHover(sliceID(at: location))
            case .ended:
                setHover(nil)
            }
        }
        .accessibilityHidden(true)
    }

    private var ring: some View {
        ZStack {
            // Paredes do modo 3D: mesma fatia repetida para baixo,
            // escurecida, atrás da face superior.
            if is3D {
                ForEach(Array(stride(from: depth, through: 2, by: -2)), id: \.self) { step in
                    arcs(wall: true)
                        .offset(y: step)
                }
            }
            arcs(wall: false)
        }
        .frame(width: donutSize, height: donutSize)
    }

    private func arcs(wall: Bool) -> some View {
        let items = fractions()
        let gap = 0.006 // respiro entre fatias, em fração do círculo
        return ZStack {
            ForEach(Array(items.enumerated()), id: \.element.slice.id) { index, item in
                let local = sliceProgress(index: index)
                let start = item.start + gap
                let end = max(start, item.end - gap)
                let shownEnd = start + (end - start) * local
                let dimmed = highlightedID != nil && highlightedID != item.slice.id
                Circle()
                    .trim(from: start, to: shownEnd)
                    .stroke(
                        wall
                            ? item.slice.color.opacity(dimmed ? 0.25 : 0.55)
                            : (dimmed ? Theme.secondaryText.opacity(0.35)
                                      : item.slice.color),
                        style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                    )
                    .overlay {
                        if wall {
                            Circle()
                                .trim(from: start, to: shownEnd)
                                .stroke(Color.black.opacity(0.32),
                                        style: StrokeStyle(lineWidth: ringWidth,
                                                           lineCap: .round))
                        }
                    }
                    .rotationEffect(.degrees(-90))
                    .padding(ringWidth / 2 + 6)
                    .offset(explodeOffset(for: item, wall: wall))
                    .animation(reduceMotion ? nil
                               : .spring(response: 0.45, dampingFraction: 0.75),
                               value: highlightedID)
            }
        }
    }

    /// Fatia selecionada avança para fora do anel (só a face superior).
    private func explodeOffset(for item: (slice: DonutSlice, start: Double, end: Double),
                               wall: Bool) -> CGSize {
        guard !wall, highlightedID == item.slice.id else { return .zero }
        let mid = (item.start + item.end) / 2 * 2 * Double.pi - Double.pi / 2
        return CGSize(width: cos(mid) * 8, height: sin(mid) * 8)
    }

    private func sliceProgress(index: Int) -> Double {
        if reduceMotion { return 1 }
        return min(max(progress * 1.7 - Double(index) * 0.14, 0), 1)
    }

    private func runEntrance() {
        guard !reduceMotion else { progress = 1; return }
        progress = 0
        withAnimation(.easeOut(duration: 0.9)) { progress = 1 }
    }

    // MARK: Centro e legenda

    private var centerLabel: some View {
        VStack(spacing: DS.space1) {
            Text(selected?.label ?? "Total")
                .font(DS.caption)
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(money(selected?.value ?? total, hidden: hidden))
                .font(DS.value)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil
                           : .spring(response: 0.45, dampingFraction: 0.8),
                           value: highlightedID)
            if let selected, total > 0 {
                Text("\(Int((selected.value / total * 100).rounded()))% do mês")
                    .font(DS.caption)
                    .foregroundStyle(Theme.secondaryText)
            } else if let centerSubtitle {
                Text(centerSubtitle)
                    .font(DS.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(width: donutSize - ringWidth * 2 - 14)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: DS.space1) {
            ForEach(slices) { slice in
                let dimmed = highlightedID != nil && highlightedID != slice.id
                Button {
                    toggle(slice.id)
                } label: {
                    HStack(spacing: DS.space3) {
                        Circle()
                            .fill(dimmed ? Theme.secondaryText.opacity(0.35)
                                         : slice.color)
                            .frame(width: 10, height: 10)
                        Text(slice.label)
                            .font(highlightedID == slice.id
                                  ? DS.itemTitle : DS.secondary.weight(.medium))
                            .lineLimit(1)
                        Spacer(minLength: DS.space2)
                        Text(money(slice.value, hidden: hidden))
                            .font(DS.secondary.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if showLegendPercent {
                            Text(total > 0
                                 ? "\(Int((slice.value / total * 100).rounded()))%"
                                 : "0%")
                                .font(DS.secondary)
                                .monospacedDigit()
                                .foregroundStyle(Theme.secondaryText)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                    .frame(minHeight: legendRowHeight)
                    .contentShape(Rectangle())
                    .opacity(dimmed ? 0.55 : 1)
                }
                .buttonStyle(.plain)
                // Hover na linha da legenda destaca a fatia; sair
                // da linha limpa (o clique continua fixando).
                .onHover { hovering in
                    if hovering {
                        setHover(slice.id)
                    } else if hoverID == slice.id {
                        setHover(nil)
                    }
                }
                .accessibilityLabel(accessibilityText(for: slice))
                .accessibilityAddTraits(highlightedID == slice.id ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25),
                   value: highlightedID)
    }

    private func accessibilityText(for slice: DonutSlice) -> String {
        let percent = total > 0
            ? Int((slice.value / total * 100).rounded()) : 0
        if hidden {
            return "\(slice.label), \(percent)% do mês, valor oculto"
        }
        return "\(slice.label), \(money(slice.value, hidden: false)), \(percent)% do mês"
    }

    // MARK: Toque

    private func toggle(_ id: String) {
        withAnimation(reduceMotion ? nil
                      : .spring(response: 0.45, dampingFraction: 0.75)) {
            selectedID = selectedID == id ? nil : id
        }
    }

    private func setHover(_ id: String?) {
        guard hoverID != id else { return }
        withAnimation(reduceMotion ? nil
                      : .spring(response: 0.45, dampingFraction: 0.75)) {
            hoverID = id
        }
    }

    /// Fatia sob um ponto do anel; nil no centro ou fora do anel.
    private func sliceID(at location: CGPoint) -> String? {
        let center = donutSize / 2
        var dx = location.x - center
        var dy = location.y - center
        // Desfaz o achatamento do modo 3D para achar a fatia certa.
        if is3D {
            dx /= 1.06
            dy /= 0.74
        }
        let radius = (dx * dx + dy * dy).squareRoot()
        let outer = donutSize / 2 - 6
        let inner = outer - ringWidth
        guard radius >= inner - 6, radius <= outer + 12 else { return nil }
        var angle = atan2(dy, dx) + Double.pi / 2
        if angle < 0 { angle += 2 * Double.pi }
        let fraction = angle / (2 * Double.pi)
        return fractions().first(where: {
            fraction >= $0.start && fraction < $0.end
        })?.slice.id
    }

    private func tap(at location: CGPoint) {
        if let hit = sliceID(at: location) {
            toggle(hit)
        } else if selectedID != nil {
            // Toque no centro (ou fora das fatias) limpa o fixado.
            toggle(selectedID!)
        }
    }
}

/// Alternância discreta 3D / plano do donut, no padrão visual do app.
struct DonutModeToggle: View {
    @Binding var is3D: Bool

    var body: some View {
        HStack(spacing: DS.space1) {
            option(title: "3D", active: is3D) { is3D = true }
            option(title: "Plano", active: !is3D) { is3D = false }
        }
        .padding(DS.space1)
        .background(Theme.secondaryText.opacity(0.14), in: Capsule())
    }

    private func option(title: String, active: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.chip)
                .foregroundStyle(active ? Color.white : Theme.secondaryText)
                .padding(.horizontal, DS.space3)
                .frame(minHeight: 28)
                .background {
                    if active {
                        Capsule().fill(Theme.mainGradient)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Gráfico \(title)")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
