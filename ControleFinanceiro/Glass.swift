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

    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content
                .background(Theme.darkCard,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Theme.darkCardStroke, lineWidth: 1)
                )
        } else if #available(iOS 26, macOS 26, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            content.background(.ultraThinMaterial,
                               in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08))
                )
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
                        ? [Theme.deepGreen.opacity(0.30), Color.clear, Color.clear]
                        : [Theme.deepGreen.opacity(0.10), Color.clear,
                           Theme.graphite.opacity(0.08)],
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
    // Grade de 8pt
    static let spaceXS: CGFloat = 4
    static let spaceS: CGFloat = 8
    static let spaceM: CGFloat = 16
    static let spaceL: CGFloat = 24
    static let screenPadding: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let cardSpacing: CGFloat = 16
    // Raios
    static let cardRadius: CGFloat = 20
    static let buttonRadius: CGFloat = 14
    static let chipRadius: CGFloat = 999
    static let iconTileRadius: CGFloat = 10
    // Alvos de toque
    static let buttonHeight: CGFloat = 44
    static let iconButtonSize: CGFloat = 44
    static let iconSize: CGFloat = 17
    // Tipografia (escala única, Dynamic Type)
    static let screenTitle = Font.title2.weight(.bold)
    static let cardTitle = Font.headline               // 17 semibold
    static let itemTitle = Font.subheadline.weight(.semibold)
    static let body = Font.body
    static let secondary = Font.subheadline
    static let caption = Font.caption
    static let chip = Font.caption.weight(.semibold)
    static let button = Font.subheadline.weight(.semibold)
    static let value = Font.title3.weight(.bold)
    static let valueLarge = Font.system(size: 34, weight: .bold, design: .rounded)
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
        font(.system(size: DS.iconSize, weight: .semibold))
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
            VStack(alignment: .leading, spacing: DS.spaceXS) {
                Text(title).screenTitleStyle()
                if let subtitle {
                    Text(subtitle).secondaryStyle()
                }
            }
            Spacer(minLength: DS.spaceS)
            action()
        }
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
    let title: String
    var icon: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .center, spacing: DS.spaceS) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: DS.iconSize, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).cardTitleStyle()
                if let subtitle {
                    Text(subtitle).captionStyle()
                }
            }
            Spacer(minLength: DS.spaceS)
            action()
        }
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
        .background(color.opacity(0.16), in: Capsule())
        .lineLimit(1)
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
                    .strokeBorder(border, lineWidth: 1)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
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
            return AnyShapeStyle(colorScheme == .dark
                ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
        case .tertiary:
            return AnyShapeStyle(Color.clear)
        case .destructive:
            return AnyShapeStyle(Theme.dangerText)
        }
    }

    private var border: Color {
        switch kind {
        case .secondary:
            return colorScheme == .dark
                ? Color.white.opacity(0.22) : Color.black.opacity(0.14)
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
                    .font(.system(size: DS.iconSize, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(label).itemTitleStyle()
                Spacer(minLength: DS.spaceS)
                Text(dateText)
                    .font(DS.button)
                    .foregroundStyle(Theme.accentText)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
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
            VStack(alignment: .leading, spacing: 2) {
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
                .background(fieldBackground, in: Circle())
                .overlay(Circle().strokeBorder(fieldStroke, lineWidth: 1))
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
                        Circle().strokeBorder(Theme.accentText, lineWidth: 2)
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

    private var fieldBackground: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private var fieldStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.10)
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
                    .font(.system(size: DS.iconSize, weight: .semibold))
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
            .background(fieldBackground,
                        in: RoundedRectangle(cornerRadius: DS.buttonRadius,
                                             style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.buttonRadius,
                                 style: .continuous)
                    .strokeBorder(showError ? Theme.dangerText
                                  : focused ? Theme.accentText : fieldStroke,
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

    private var fieldBackground: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private var fieldStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.10)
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
                        .background(closeBackground, in: Circle())
                        .overlay(Circle().strokeBorder(closeStroke,
                                                       lineWidth: 1))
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
        .presentationCornerRadius(28)
        #endif
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #endif
    }

    private var closeBackground: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.05)
    }

    private var closeStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.10)
    }
}
