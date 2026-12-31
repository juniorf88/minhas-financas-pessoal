import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Paleta única: 3 cores, nada além
//
// 1. Verde-vivo #22C55E — ação, acento, positivo, marca.
// 2. Grafite #17181C — fundos, texto, cards do escuro.
// 3. Âmbar #F59E0B — apoio quente: atenção, negativo, destrutivo
//    e vida no tema claro. Substitui vermelho e âmbar antigos.
// Tons claros/escuros são a mesma cor em outra luminosidade, não
// uma quarta cor. Neutros (branco, cinzas de texto/borda) não são
// cor de marca. Exceções fora da paleta: cores de categoria do
// anel (dado, não marca), logos de banco e bandeiras de cartão.

enum Theme {
    static let vividGreen = Color(red: 0.133, green: 0.773, blue: 0.369) // #22C55E
    static let deepGreen = Color(red: 0.086, green: 0.396, blue: 0.204) // #166534
    static let graphite = Color(red: 0.090, green: 0.094, blue: 0.110)  // #17181C
    /// Fundo claro: branco limpo neutro, sem tom bege/creme.
    static let lightBackground = Color(red: 0.96, green: 0.96, blue: 0.97) // #F5F5F7
    /// Fundo do tema escuro: grafite profundo, um passo acima do
    /// preto absoluto. O preto puro apagava a separação dos cards
    /// e cansava a leitura (pedido do Junior); o espírito do
    /// mockup fica, com contraste real entre fundo e card.
    static let trueBlack = Color(red: 0.055, green: 0.059, blue: 0.071) // #0E0F12
    /// Grafite dos cards no escuro: dois passos acima do fundo,
    /// separação nítida sem clarear o tema.
    static let darkCard = Color(red: 0.114, green: 0.122, blue: 0.141)  // #1D1F24
    static let darkCardStroke = Color.white.opacity(0.20)
    /// Âmbar de lâmpada do botão de tema: a cor que o Junior
    /// aprovou, nos dois temas. Mesma 3ª cor da paleta.
    static let lampAmber = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B

    /// Cor dinâmica por aparência (claro/escuro), sem depender de environment.
    static func adaptive(light: Color, dark: Color) -> Color {
        #if os(iOS)
        return Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
        #elseif os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(dark) : NSColor(light)
        })
        #else
        return light
        #endif
    }

    /// Texto secundário com contraste AA nos dois temas.
    /// (O .secondary do sistema ficava lavado sobre o vidro/gradiente.)
    static var secondaryText: Color {
        adaptive(light: Color(red: 0.32, green: 0.33, blue: 0.31),
                 dark: Color(red: 0.831, green: 0.847, blue: 0.827)) // #D4D8D3
    }

    /// Verde de texto/ícone: profundo no claro, vivo e legível no escuro.
    static var accentText: Color {
        adaptive(light: deepGreen,
                 dark: Color(red: 0.290, green: 0.871, blue: 0.502)) // #4ADE80
    }

    /// Âmbar de atenção (3ª cor da paleta): negativo, despesa,
    /// atraso e destrutivo. Profundo no claro (AA), vivo no escuro.
    static var dangerText: Color {
        adaptive(light: Color(red: 0.706, green: 0.325, blue: 0.035), // #B45309
                 dark: Color(red: 0.984, green: 0.749, blue: 0.141))  // #FBBF24
    }

    /// Gradiente principal aprovado na tela inicial: verde profundo
    /// → grafite. Usado em botão primário, avatar, cartão selecionado
    /// e badges, nos dois temas (sem verde neon de fundo).
    static var mainGradient: LinearGradient {
        LinearGradient(colors: [deepGreen, graphite],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Preenchimento de campo/controle secundário (antes duplicado em
    /// cinco arquivos com os mesmos valores).
    static var surfaceFill: Color {
        adaptive(light: Color.black.opacity(0.05),
                 dark: Color.white.opacity(0.10))
    }

    /// Fundo sólido de popup/folha: branco limpo no claro,
    /// grafite profundo no escuro, um passo acima do fundo da
    /// tela para a folha se separar sem clarear o tema.
    static var sheetBackground: Color {
        adaptive(light: lightBackground,
                 dark: Color(red: 0.078, green: 0.086, blue: 0.102)) // #14161A
    }

    /// Fundo de tela/barra lateral nos dois temas, fonte única.
    static var screenBackground: Color {
        adaptive(light: lightBackground, dark: trueBlack)
    }

    /// Borda de campo/controle secundário em repouso.
    static var surfaceStroke: Color {
        adaptive(light: Color.black.opacity(0.10),
                 dark: Color.white.opacity(0.22))
    }

    /// Borda de botão secundário (um passo acima da de campo).
    static var secondaryButtonStroke: Color {
        adaptive(light: Color.black.opacity(0.14),
                 dark: Color.white.opacity(0.22))
    }

    /// Apoio no tema claro: verde profundo em tinta suave (mesma
    /// 1ª cor da paleta), sem amarelo estranho nos tiles. O âmbar
    /// fica só para atenção/negativo, onde tem significado.
    static var supportAccent: Color { accentText }
    /// Fundo suave dos tiles de ícone no claro: tinta de verde.
    static var supportAccentFill: Color {
        adaptive(light: deepGreen.opacity(0.10),
                 dark: Color.clear)
    }

    /// Vermelho vivo, exceção pontual pedida pelo Junior só para
    /// lixeira e ação destrutiva. Fora disso, a paleta segue com
    /// 3 cores: verde-vivo, grafite e âmbar.
    static var dangerRed: Color {
        adaptive(light: Color(red: 0.898, green: 0.224, blue: 0.208), // #E53935
                 dark: Color(red: 1.000, green: 0.271, blue: 0.227))  // #FF453A
    }
    static var dangerRedFill: Color { dangerRed.opacity(0.12) }

    /// Aviso (vencimento próximo, preço antigo): mesma família
    /// âmbar do dangerText, um tom acima no claro.
    static var warningText: Color {
        adaptive(light: Color(red: 0.851, green: 0.467, blue: 0.024), // #D97706
                 dark: Color(red: 0.984, green: 0.749, blue: 0.141))  // #FBBF24
    }

    /// Gradiente dos badges de instituição no tema escuro: mesmo tom
    /// do cartão do box "Suas contas", na versão profunda → grafite
    /// (legível, sem verde neon competindo com a logo).
    static var darkBadgeGradient: LinearGradient {
        LinearGradient(colors: [deepGreen, graphite],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Cores de categoria do anel (dado, fora das 3 de marca):
    /// vivas e distinguíveis entre si, saturação controlada para
    /// não vulgarizar; legíveis sobre branco e sobre preto.
    static func categoryColor(_ category: String) -> Color {
        switch category {
        case "Mercado": return Color(red: 0.086, green: 0.639, blue: 0.290)     // #16A34A verde
        case "Transporte": return Color(red: 0.145, green: 0.388, blue: 0.922)  // #2563EB azul
        case "Moradia": return Color(red: 0.918, green: 0.345, blue: 0.047)     // #EA580C laranja
        case "Saúde": return Color(red: 0.031, green: 0.569, blue: 0.698)       // #0891B2 ciano
        case "Lazer": return Color(red: 0.792, green: 0.541, blue: 0.016)       // #CA8A04 dourado
        case "Assinaturas": return Color(red: 0.051, green: 0.580, blue: 0.533) // #0D9488 teal
        case "Educação": return Color(red: 0.310, green: 0.275, blue: 0.898)    // #4F46E5 índigo
        case "Dívidas": return Color(red: 0.863, green: 0.149, blue: 0.149)     // #DC2626 vermelho
        default: return Color(red: 0.392, green: 0.455, blue: 0.545)            // #64748B ardósia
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

// MARK: - Identidade visual da instituição (badge)
//
// Logo oficial carregada em tempo de execução a partir do domínio
// oficial da instituição (favicon público do site oficial, via
// serviço de favicons do Google), com cache em memória e disco.
// Nada de asset de marca embutido no repositório público. Enquanto
// carrega, offline ou instituição desconhecida: fallback imediato
// para o badge de cor + monograma. Conta em dinheiro/carteira usa
// ícone de carteira (SF Symbol).

struct InstitutionBadge: View {
    let account: Account
    var size: CGFloat = 40
    @Environment(\.colorScheme) private var colorScheme

    /// Prévia ao vivo (ex.: formulário "Adicionar conta"): monta uma
    /// conta transitória, sem inserir no SwiftData, só para o badge
    /// reconhecer a instituição pelo nome digitado.
    init(name: String, type: AccountType, size: CGFloat = 40) {
        self.account = Account(name: name, type: type, initialBalance: 0)
        self.size = size
    }

    init(account: Account, size: CGFloat = 40) {
        self.account = account
        self.size = size
    }

    private var isDark: Bool { colorScheme == .dark }

    private var normalized: String {
        account.name.folding(options: .diacriticInsensitive,
                             locale: Locale(identifier: "pt_BR")).lowercased()
    }

    private var isWallet: Bool {
        account.type == .dinheiro || normalized.contains("carteira")
    }

    /// Domínio oficial da instituição, para carregar a logo em runtime.
    private var officialDomain: String? {
        let n = normalized
        func has(_ terms: [String]) -> Bool { terms.contains { n.contains($0) } }
        switch true {
        case has(["itau"]): return "itau.com.br"
        case has(["bradesco"]): return "bradesco.com.br"
        case has(["banco do brasil"]) || n == "bb": return "bb.com.br"
        case has(["caixa"]): return "caixa.gov.br"
        case has(["santander"]): return "santander.com.br"
        case has(["nubank", "nu pagamentos"]) || n == "nu": return "nubank.com.br"
        case has(["inter"]): return "bancointer.com.br"
        case has(["c6"]): return "c6bank.com.br"
        case has(["picpay"]): return "picpay.com"
        case has(["mercado pago", "mercadopago"]): return "mercadopago.com.br"
        case has(["recargapay"]): return "recargapay.com.br"
        case has(["btg"]): return "btgpactual.com"
        case has(["xp"]): return "xpi.com.br"
        case has(["genial"]): return "genialinvestimentos.com.br"
        case has(["pagbank", "pagseguro"]): return "pagbank.com.br"
        case has(["neon"]): return "neon.com.br"
        case has(["will bank"]) || n == "will": return "willbank.com.br"
        case has(["original"]): return "original.com.br"
        case has(["safra"]): return "safra.com.br"
        case has(["sicoob"]): return "sicoob.com.br"
        case has(["sicredi"]): return "sicredi.com.br"
        case has(["banrisul"]): return "banrisul.com.br"
        case has(["stone"]): return "stone.com.br"
        case has(["efi", "gerencianet"]): return "sejaefi.com.br"
        default: return nil
        }
    }

    /// (monograma, cor de fundo, cor do texto) — fallback offline.
    private var style: (String, Color, Color) {
        let n = normalized
        func has(_ terms: [String]) -> Bool { terms.contains { n.contains($0) } }
        switch true {
        case has(["inter"]):
            return ("inter", Color(red: 1.00, green: 0.48, blue: 0.00), .white)
        case has(["itau"]):
            return ("itau", Color(red: 0.00, green: 0.18, blue: 0.53), .white)
        case has(["nubank", "nu pagamentos"]) || n == "nu":
            return ("nu", Color(red: 0.51, green: 0.07, blue: 0.82), .white)
        case has(["caixa"]):
            return ("caixa", Color(red: 0.00, green: 0.36, blue: 0.71), .white)
        case has(["bradesco"]):
            return ("bradesco", Color(red: 0.80, green: 0.00, blue: 0.18), .white)
        case has(["santander"]):
            return ("santander", Color(red: 0.93, green: 0.00, blue: 0.00), .white)
        case has(["banco do brasil"]) || n == "bb":
            return ("bb", Color(red: 0.99, green: 0.87, blue: 0.00),
                    Color(red: 0.00, green: 0.20, blue: 0.55))
        case has(["recargapay"]):
            return ("recarga", Color(red: 0.00, green: 0.55, blue: 0.38), .white)
        case has(["c6"]):
            return ("c6", Color.black, .white)
        case has(["btg"]):
            return ("btg", Color(red: 0.00, green: 0.10, blue: 0.35), .white)
        case has(["genial"]):
            return ("genial", Color(red: 0.10, green: 0.10, blue: 0.35), .white)
        case has(["xp"]):
            return ("xp", Color.black, Color(red: 0.85, green: 0.70, blue: 0.25))
        case has(["picpay"]):
            return ("picpay", Color(red: 0.10, green: 0.60, blue: 0.30), .white)
        case has(["mercado pago", "mercadopago"]):
            return ("mp", Color(red: 0.00, green: 0.62, blue: 0.90), .white)
        case has(["sicoob"]):
            return ("sicoob", Color(red: 0.00, green: 0.45, blue: 0.35), .white)
        case has(["sicredi"]):
            return ("sicredi", Color(red: 0.35, green: 0.65, blue: 0.20), .white)
        case has(["pagbank", "pagseguro"]):
            return ("pagbank", Color(red: 0.00, green: 0.58, blue: 0.32), .white)
        case has(["neon"]):
            return ("neon", Color(red: 0.00, green: 0.60, blue: 0.68),
                    Color(red: 0.00, green: 0.15, blue: 0.25))
        case has(["will bank"]) || n == "will":
            return ("will", Color(red: 1.00, green: 0.85, blue: 0.00),
                    Color(red: 0.10, green: 0.10, blue: 0.10))
        case has(["original"]):
            return ("original", Color(red: 0.00, green: 0.55, blue: 0.30), .white)
        case has(["safra"]):
            return ("safra", Color(red: 0.00, green: 0.20, blue: 0.45), .white)
        case has(["banrisul"]):
            return ("banrisul", Color(red: 0.00, green: 0.35, blue: 0.65), .white)
        case has(["stone"]):
            return ("stone", Color(red: 0.00, green: 0.55, blue: 0.32), .white)
        case has(["efi", "gerencianet"]):
            return ("efi", Color(red: 0.95, green: 0.45, blue: 0.05), .white)
        default:
            let initial = account.name.trimmingCharacters(in: .whitespaces).first
                .map { String($0).lowercased() } ?? "?"
            return (initial, Theme.deepGreen, .white)
        }
    }

    var body: some View {
        Group {
            if isWallet {
                Image(systemName: "wallet.bifold.fill")
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background {
                        RoundedRectangle(cornerRadius: size * 0.28,
                                         style: .continuous)
                            .fill(isDark
                                  ? AnyShapeStyle(Theme.darkBadgeGradient)
                                  : AnyShapeStyle(Theme.graphite))
                    }
            } else if let domain = officialDomain {
                InstitutionLogoView(domain: domain, size: size) {
                    fallbackBadge
                }
            } else {
                fallbackBadge
            }
        }
        .accessibilityHidden(true)
    }

    /// Badge cor + monograma: fallback enquanto a logo carrega,
    /// offline ou instituição desconhecida.
    private var fallbackBadge: some View {
                Text(style.0)
                    .font(.system(size: size * (style.0.count > 4 ? 0.24 : style.0.count > 2 ? 0.30 : 0.40),
                                  weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isDark ? Color.white : style.2)
                    .padding(.horizontal, size * 0.18)
                    .frame(minWidth: size, minHeight: size)
                    .background {
                        RoundedRectangle(cornerRadius: size * 0.28,
                                         style: .continuous)
                            .fill(isDark
                                  ? AnyShapeStyle(Theme.darkBadgeGradient)
                                  : AnyShapeStyle(style.1))
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: DS.hairline)
                    )
    }
}

// MARK: - Logo oficial em runtime (cache memória + disco)

/// Cache de logos: memória (NSCache) + disco (Caches do app).
/// A imagem vem do domínio oficial da instituição; nenhum asset
/// de marca é embutido no app/repositório.
final class InstitutionLogoCache {
    static let shared = InstitutionLogoCache()
    private let memory = NSCache<NSString, NSData>()

    private var cacheDirectory: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("institution-logos", isDirectory: true)
    }

    private func fileURL(for domain: String) -> URL? {
        cacheDirectory?.appendingPathComponent(
            domain.replacingOccurrences(of: ".", with: "_") + ".img")
    }

    func cachedData(for domain: String) -> Data? {
        if let data = memory.object(forKey: domain as NSString) {
            return data as Data
        }
        if let url = fileURL(for: domain),
           let data = try? Data(contentsOf: url), !data.isEmpty {
            memory.setObject(data as NSData, forKey: domain as NSString)
            return data
        }
        return nil
    }

    func store(_ data: Data, for domain: String) {
        memory.setObject(data as NSData, forKey: domain as NSString)
        guard let directory = cacheDirectory, let url = fileURL(for: domain)
        else { return }
        try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    func load(domain: String) async -> Data? {
        if let cached = cachedData(for: domain) { return cached }
        guard let url = URL(string:
            "https://www.google.com/s2/favicons?domain=\(domain)&sz=128")
        else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  !data.isEmpty else { return nil }
            store(data, for: domain)
            return data
        } catch {
            return nil
        }
    }
}

/// Mostra a logo oficial sobre fundo branco arredondado (legível nos
/// temas claro e escuro); enquanto carrega ou se falhar, mostra o
/// fallback (badge cor + monograma) sem salto de layout.
/// No tema escuro, a logo vai menor sobre plaquinha branca dentro do
/// gradiente verde profundo → grafite (mesmo tom do cartão de "Suas
/// contas"): cores neon de algumas logos (ex. RecargaPay) perdem
/// área e a identificação fica legível. Tamanho total inalterado.
struct InstitutionLogoView<Fallback: View>: View {
    let domain: String
    var size: CGFloat = 40
    @ViewBuilder var fallback: () -> Fallback
    @State private var logoData: Data?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let logoData, let image = platformImage(from: logoData) {
                if colorScheme == .dark {
                    image
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.20)
                        .background(Color.white,
                                    in: RoundedRectangle(cornerRadius: size * 0.20,
                                                         style: .continuous))
                        .padding(size * 0.07)
                        .frame(width: size, height: size)
                        .background(Theme.darkBadgeGradient,
                                    in: RoundedRectangle(cornerRadius: size * 0.28,
                                                         style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: DS.hairline)
                        )
                } else {
                    image
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.14)
                        .frame(width: size, height: size)
                        .background(Color.white,
                                    in: RoundedRectangle(cornerRadius: size * 0.28,
                                                         style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                                .strokeBorder(Color.black.opacity(0.08), lineWidth: DS.hairline)
                        )
                }
            } else {
                fallback()
                    .frame(minWidth: size, minHeight: size)
            }
        }
        .task(id: domain) {
            if let cached = InstitutionLogoCache.shared.cachedData(for: domain) {
                logoData = cached
            } else {
                logoData = await InstitutionLogoCache.shared.load(domain: domain)
            }
        }
    }

    private func platformImage(from data: Data) -> Image? {
        #if os(iOS)
        guard let uiImage = UIImage(data: data) else { return nil }
        return Image(uiImage: uiImage)
        #elseif os(macOS)
        guard let nsImage = NSImage(data: data) else { return nil }
        return Image(nsImage: nsImage)
        #else
        return nil
        #endif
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
        // pt-BR: só a primeira letra maiúscula ("Dezembro de 2026"),
        // nunca .capitalized, que gera "Dezembro De 2026".
        let text = formatted(.dateTime.month(.wide).year()
            .locale(Locale(identifier: "pt_BR")))
        return text.prefix(1).uppercased() + String(text.dropFirst())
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

    /// Lançamento conta nos totais só se a conta dele ainda existe
    /// (ou se foi lançado sem conta). Conta excluída deixa o
    /// lançamento visível no extrato para excluir, mas fora dos
    /// totais — nada de valor órfão no chip/saldo sem origem.
    static func isLinked(_ t: FinanceTransaction, accounts: [Account]) -> Bool {
        guard let accountID = t.accountID else { return true }
        return accounts.contains { $0.id == accountID }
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

    /// Compras de um cartão. Compras antigas sem cartão (cardID nil)
    /// contam para o primeiro cartão cadastrado.
    static func purchases(of card: CardConfig, in purchases: [CardPurchase],
                          isFirst: Bool) -> [CardPurchase] {
        purchases.filter { $0.cardID == card.id || ($0.cardID == nil && isFirst) }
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

// MARK: - Assinaturas no cartão (geração mensal)
//
// Cada assinatura ativa gera, uma vez por mês, a cobrança do mês
// atual: uma CardPurchase de 1 parcela (entra na fatura e no
// limite usado) + um lançamento de despesa ligado a ela pelo
// sourceID (entra no extrato e no anel pela categoria, sem conta:
// o débito na conta acontece no pagamento da fatura, que separa
// a parte das assinaturas para não contar a despesa duas vezes).
// Idempotente: lastGeneratedMonthKey + checagem de cobrança
// existente. Não retroage: mês passado sem cobrança fica sem,
// só o mês atual é gerado ao abrir o app ou virar o mês.

enum SubscriptionService {
    static func monthKey(year: Int, month: Int) -> String {
        String(format: "%04d-%02d", year, month)
    }

    static var currentMonthKey: String {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return monthKey(year: c.year ?? 2026, month: c.month ?? 1)
    }

    /// Data da cobrança no mês: dia informado, limitado ao
    /// último dia em mês curto.
    static func chargeDate(billingDay: Int, year: Int, month: Int) -> Date? {
        let cal = Calendar.current
        guard let first = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = cal.range(of: .day, in: .month, for: first)
        else { return nil }
        let day = min(max(billingDay, 1), range.count)
        return cal.date(from: DateComponents(year: year, month: month, day: day))
    }

    /// Gera a cobrança do mês atual de cada assinatura ativa.
    /// Seguro chamar toda abertura do app: mês já gerado não duplica.
    @MainActor
    static func generateCurrentMonth(context: ModelContext) {
        let cal = Calendar.current
        let now = Date()
        let comps = cal.dateComponents([.year, .month], from: now)
        guard let year = comps.year, let month = comps.month else { return }
        let key = monthKey(year: year, month: month)

        guard let subscriptions = try? context.fetch(FetchDescriptor<CardSubscription>()),
              let purchases = try? context.fetch(FetchDescriptor<CardPurchase>()),
              let cards = try? context.fetch(FetchDescriptor<CardConfig>())
        else { return }

        var changed = false
        for sub in subscriptions where sub.isActive && !sub.isEnded {
            guard sub.amount > 0,
                  sub.lastGeneratedMonthKey != key,
                  let cardID = sub.cardID,
                  cards.contains(where: { $0.id == cardID }),
                  let charge = chargeDate(billingDay: sub.billingDay,
                                          year: year, month: month)
            else { continue }
            // Começa no futuro: nada neste mês. Começou neste mês
            // depois do dia de cobrança: a primeira cobrança é o
            // próprio início (não perde o mês, não retroage).
            let start = cal.startOfDay(for: sub.startDate)
            guard let monthEnd = cal.date(byAdding: .month, value: 1,
                                          to: cal.date(from: DateComponents(
                                            year: year, month: month, day: 1)) ?? now)
            else { continue }
            if start >= monthEnd { continue }
            let effectiveCharge = max(charge, min(start, monthEnd.addingTimeInterval(-1)))
            if let end = sub.endDate, cal.startOfDay(for: end) < effectiveCharge {
                continue
            }
            // Cobrança já existe (ex.: backup restaurado): só marca.
            let exists = purchases.contains {
                $0.subscriptionID == sub.id && $0.subscriptionMonthKey == key
            }
            if !exists {
                let purchase = CardPurchase(
                    desc: sub.name, totalAmount: sub.amount, installments: 1,
                    purchaseDate: effectiveCharge, cardID: cardID,
                    subscriptionID: sub.id, subscriptionMonthKey: key)
                context.insert(purchase)
                context.insert(FinanceTransaction(
                    kind: .despesa, desc: sub.name, amount: sub.amount,
                    category: sub.category, date: effectiveCharge,
                    accountID: nil, sourceID: purchase.id))
            }
            sub.lastGeneratedMonthKey = key
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Cobranças geradas de uma assinatura, da mais recente à antiga.
    static func charges(of sub: CardSubscription,
                        in purchases: [CardPurchase]) -> [CardPurchase] {
        purchases
            .filter { $0.subscriptionID == sub.id }
            .sorted { $0.purchaseDate > $1.purchaseDate }
    }

    /// Apaga uma cobrança gerada e o lançamento ligado a ela.
    /// O mês continua marcado como gerado: não volta sozinha.
    @MainActor
    static func deleteCharge(_ purchase: CardPurchase, context: ModelContext) {
        if let linked = try? context.fetch(FetchDescriptor<FinanceTransaction>()),
           let transaction = linked.first(where: { $0.sourceID == purchase.id }) {
            context.delete(transaction)
        }
        context.delete(purchase)
    }

    /// Depois de editar a assinatura, a cobrança do mês atual
    /// (ainda não paga) acompanha nome, valor, dia, cartão e
    /// categoria novos. Cobrança de mês passado não muda.
    @MainActor
    static func syncCurrentCharge(of sub: CardSubscription,
                                  context: ModelContext) {
        let key = currentMonthKey
        guard let purchases = try? context.fetch(FetchDescriptor<CardPurchase>()),
              let purchase = purchases.first(where: {
                  $0.subscriptionID == sub.id && $0.subscriptionMonthKey == key
              }),
              purchase.paidInstallments == 0
        else { return }
        let comps = Calendar.current.dateComponents([.year, .month], from: Date())
        purchase.desc = sub.name
        purchase.totalAmount = sub.amount
        purchase.cardID = sub.cardID
        if let year = comps.year, let month = comps.month,
           let charge = chargeDate(billingDay: sub.billingDay,
                                   year: year, month: month) {
            purchase.purchaseDate = charge
        }
        if let transactions = try? context.fetch(FetchDescriptor<FinanceTransaction>()),
           let transaction = transactions.first(where: { $0.sourceID == purchase.id }) {
            transaction.desc = sub.name
            transaction.amount = sub.amount
            transaction.category = sub.category
            transaction.date = purchase.purchaseDate
        }
        try? context.save()
    }
}

// MARK: - Avatar do perfil (foto local, sem servidor)
//
// Foto escolhida da biblioteca/arquivos, redimensionada para ~512px
// JPEG e guardada localmente (@AppStorage com Data). Sem upload:
// nada sai do aparelho. Remover volta para a inicial do nome.

/// Conversão da foto de perfil, compartilhada entre o avatar das
/// Configurações/sidebar e a escolha de foto nas Boas-vindas.
enum ProfilePhoto {
    static func image(from data: Data) -> Image? {
        #if os(iOS)
        guard let uiImage = UIImage(data: data) else { return nil }
        return Image(uiImage: uiImage)
        #elseif os(macOS)
        guard let nsImage = NSImage(data: data) else { return nil }
        return Image(nsImage: nsImage)
        #else
        return nil
        #endif
    }

    /// Redimensiona para no máximo 512px e devolve JPEG local.
    static func resizedJPEG(from data: Data) -> Data? {
        #if os(iOS)
        guard let source = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 512
        let scale = min(1, maxSide / max(source.size.width, source.size.height))
        let target = CGSize(width: source.size.width * scale,
                            height: source.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in
            source.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.82)
        #elseif os(macOS)
        guard let source = NSImage(data: data) else { return nil }
        let maxSide: CGFloat = 512
        let scale = min(1, maxSide / max(source.size.width, source.size.height))
        let target = NSSize(width: source.size.width * scale,
                            height: source.size.height * scale)
        let resized = NSImage(size: target)
        resized.lockFocus()
        source.draw(in: NSRect(origin: .zero, size: target),
                    from: .zero, operation: .copy, fraction: 1)
        resized.unlockFocus()
        guard let tiff = resized.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(
            using: .jpeg, properties: [.compressionFactor: 0.82])
        #else
        return nil
        #endif
    }
}

struct ProfileAvatarView: View {
    var size: CGFloat = 48
    @AppStorage("userName") private var userName = ""
    @AppStorage("avatarPhotoData") private var avatarPhotoData: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showingPhotoPicker = false
    @State private var showingFileImporter = false

    var body: some View {
        Menu {
            Button {
                showingPhotoPicker = true
            } label: {
                Label("Escolher foto", systemImage: "photo.on.rectangle")
            }
            Button {
                showingFileImporter = true
            } label: {
                Label("Escolher arquivo", systemImage: "folder")
            }
            if avatarPhotoData != nil {
                Button(role: .destructive) {
                    avatarPhotoData = nil
                } label: {
                    Label("Remover foto", systemImage: "trash")
                }
            }
        } label: {
            avatarImage
                .frame(width: max(size, 44), height: max(size, 44))
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(avatarPhotoData == nil
                            ? "Adicionar foto do perfil"
                            : "Trocar ou remover foto do perfil")
        .photosPicker(isPresented: $showingPhotoPicker,
                      selection: $pickerItem, matching: .images)
        .fileImporter(isPresented: $showingFileImporter,
                      allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    savePhoto(data)
                }
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    savePhoto(data)
                }
            }
        }
    }

    @ViewBuilder
    private var avatarImage: some View {
        if let avatarPhotoData, let image = ProfilePhoto.image(from: avatarPhotoData) {
            image
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Theme.accentText.opacity(0.6), lineWidth: DS.focusRing))
        } else {
            ZStack(alignment: .bottomTrailing) {
                Text(String(userName.first ?? "J").uppercased())
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Theme.mainGradient, in: Circle())
                Image(systemName: "camera.fill")
                    .font(.system(size: size * 0.24, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(size * 0.10)
                    .background(Theme.deepGreen, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: DS.hairline))
                    .offset(x: 2, y: 2)
            }
        }
    }

    private func savePhoto(_ data: Data) {
        avatarPhotoData = ProfilePhoto.resizedJPEG(from: data)
    }
}
