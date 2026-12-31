import Foundation

/// Cliente da API pública (não oficial) do Yahoo Finance.
/// Busca de ticker e cotação atual. Tickers da B3 digitados sem sufixo
/// são resolvidos com ".SA". Em caso de falha, quem chama mantém o
/// último preço conhecido / edição manual.
enum YahooFinance {

    struct SearchResult: Identifiable, Hashable {
        var id: String { symbol }
        let symbol: String        // ex.: PETR4.SA
        let displaySymbol: String // ex.: PETR4
        let name: String
        let exchange: String
        let quoteType: String     // EQUITY, ETF, MUTUALFUND...
    }

    struct Quote {
        let price: Double
        let dayChangePercent: Double?
        let name: String?
    }

    enum YahooError: Error {
        case invalidURL
        case notFound
        case network
    }

    private static func getJSON(_ urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else { throw YahooError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw YahooError.network
            }
            return data
        } catch let error as YahooError {
            throw error
        } catch {
            throw YahooError.network
        }
    }

    /// Busca ativos por ticker ou nome. Prioriza resultados da B3 (.SA).
    static func search(_ query: String) async throws -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        let url = "https://query1.finance.yahoo.com/v1/finance/search?q=\(encoded)&quotesCount=10&newsCount=0"
        let data = try await getJSON(url)

        struct Response: Decodable {
            struct QuoteItem: Decodable {
                let symbol: String?
                let shortname: String?
                let longname: String?
                let exchDisp: String?
                let quoteType: String?
            }
            let quotes: [QuoteItem]?
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let results: [SearchResult] = (decoded.quotes ?? []).compactMap { item in
            guard let symbol = item.symbol else { return nil }
            return SearchResult(
                symbol: symbol,
                displaySymbol: symbol.replacingOccurrences(of: ".SA", with: ""),
                name: item.longname ?? item.shortname ?? symbol,
                exchange: item.exchDisp ?? "",
                quoteType: item.quoteType ?? ""
            )
        }
        // B3 primeiro
        return results.sorted { a, b in
            let aBR = a.symbol.hasSuffix(".SA"), bBR = b.symbol.hasSuffix(".SA")
            if aBR != bBR { return aBR }
            return a.displaySymbol < b.displaySymbol
        }
    }

    /// Cotação atual de um ticker (aceita "PETR4" ou "PETR4.SA").
    static func quote(ticker: String) async throws -> Quote {
        let symbol = normalizedSymbol(ticker)
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        let url = "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=1d&range=1d"
        let data = try await getJSON(url)

        struct Response: Decodable {
            struct Chart: Decodable {
                struct Result: Decodable {
                    struct Meta: Decodable {
                        let regularMarketPrice: Double?
                        let chartPreviousClose: Double?
                        let previousClose: Double?
                        let longName: String?
                        let shortName: String?
                    }
                    let meta: Meta?
                }
                let result: [Result]?
            }
            let chart: Chart?
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let meta = decoded.chart?.result?.first?.meta,
              let price = meta.regularMarketPrice else {
            throw YahooError.notFound
        }
        var change: Double?
        if let prev = meta.chartPreviousClose ?? meta.previousClose, prev != 0 {
            change = (price - prev) / prev * 100
        }
        return Quote(price: price, dayChangePercent: change,
                     name: meta.longName ?? meta.shortName)
    }

    /// "PETR4" -> "PETR4.SA"; mantém símbolos que já têm sufixo ou são índices.
    static func normalizedSymbol(_ ticker: String) -> String {
        let t = ticker.trimmingCharacters(in: .whitespaces).uppercased()
        if t.contains(".") || t.hasPrefix("^") || t.contains("=") { return t }
        // Padrão B3: 4 letras + 1-2 dígitos (PETR4, MXRF11, B3SA3)
        let pattern = "^[A-Z]{4}[0-9]{1,2}$"
        if t.range(of: pattern, options: .regularExpression) != nil {
            return t + ".SA"
        }
        return t
    }
}

// MARK: - Painel de mercado (dólar, Ibovespa, CDI, inflação)
//
// Fontes públicas gratuitas, sem chave:
// - Dólar: AwesomeAPI (economia.awesomeapi.com.br), variação do dia.
// - Ibovespa: Yahoo Finance (^BVSP), mesmo cliente das cotações.
// - CDI: Banco Central SGS 4389 (taxa anualizada), variação contra
//   o ponto anterior da série.
// - Inflação: Banco Central SGS 13522 (IPCA acumulado em 12 meses),
//   variação contra o mês anterior.
// Cada indicador falha sozinho: quem chama mostra "sem cotação
// agora" no lugar, nunca um número inventado. Cache em
// UserDefaults guarda o último valor bom de cada indicador.

enum MarketData {

    struct Indicator: Codable, Equatable {
        var value: Double
        /// Variação: percentual no dólar/Ibovespa; pontos
        /// percentuais no CDI/inflação.
        var change: Double?
        var updatedAt: Date
    }

    struct Snapshot: Codable, Equatable {
        var dollar: Indicator?
        var ibovespa: Indicator?
        var cdi: Indicator?
        var inflation: Indicator?
    }

    private static let cacheKey = "marketSnapshotCache"

    static func cached() -> Snapshot? {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else {
            return nil
        }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    private static func save(_ snapshot: Snapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
    }

    /// Busca os quatro em paralelo. O que falhar mantém o valor do
    /// cache (se houver); o que der certo atualiza e grava o cache.
    static func fetch() async -> Snapshot {
        async let dollar = fetchDollar()
        async let ibovespa = fetchIbovespa()
        async let cdi = fetchSGS(series: 4389)
        async let inflation = fetchSGS(series: 13522)
        let previous = cached()
        var snapshot = Snapshot(
            dollar: await dollar ?? previous?.dollar,
            ibovespa: await ibovespa ?? previous?.ibovespa,
            cdi: await cdi ?? previous?.cdi,
            inflation: await inflation ?? previous?.inflation)
        // Sem nenhum valor novo, devolve o cache como está.
        if snapshot == previous, let previous { return previous }
        save(snapshot)
        return snapshot
    }

    private static func getJSON(_ urlString: String) async -> Data? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200
        else { return nil }
        return data
    }

    private static func fetchDollar() async -> Indicator? {
        guard let data = await getJSON(
            "https://economia.awesomeapi.com.br/json/last/USD-BRL")
        else { return nil }
        struct Response: Decodable {
            struct Quote: Decodable {
                let bid: String?
                let pctChange: String?
            }
            let USDBRL: Quote?
        }
        guard let quote = (try? JSONDecoder().decode(Response.self, from: data))?.USDBRL,
              let bidText = quote.bid, let bid = Double(bidText)
        else { return nil }
        return Indicator(value: bid,
                         change: quote.pctChange.flatMap(Double.init),
                         updatedAt: Date())
    }

    private static func fetchIbovespa() async -> Indicator? {
        guard let quote = try? await YahooFinance.quote(ticker: "^BVSP")
        else { return nil }
        return Indicator(value: quote.price,
                         change: quote.dayChangePercent,
                         updatedAt: Date())
    }

    /// Série do Banco Central (SGS): últimos 2 pontos, valor atual
    /// e variação em pontos percentuais contra o anterior.
    private static func fetchSGS(series: Int) async -> Indicator? {
        guard let data = await getJSON(
            "https://api.bcb.gov.br/dados/serie/bcdata.sgs.\(series)/dados/ultimos/2?formato=json")
        else { return nil }
        struct Point: Decodable {
            let data: String
            let valor: String
        }
        guard let points = try? JSONDecoder().decode([Point].self, from: data),
              let last = points.last, let value = Double(last.valor)
        else { return nil }
        var change: Double?
        if points.count > 1, let previous = Double(points[points.count - 2].valor) {
            change = value - previous
        }
        return Indicator(value: value, change: change, updatedAt: Date())
    }
}
