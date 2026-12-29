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
