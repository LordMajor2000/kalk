import Foundation

public enum FXFeeMode: Codable, Hashable, Sendable {
    case none
    case percent(Decimal)
    case fixed(Decimal) // fixed fee in source currency
}

public struct FXQuote: Hashable, Sendable {
    public let sourceAmount: Decimal
    public let sourceCurrency: CurrencyCode
    public let targetCurrency: CurrencyCode
    public let appliedRate: Decimal
    public let effectiveRate: Decimal
    public let feeInSource: Decimal
    public let netTargetAmount: Decimal
    public let rateDate: String
    public let source: FXRateSource
    public let feeSummary: String?
}

public enum FXEngine {
    /// Calculates currency conversion with either ECB reference rate or manual custom rate,
    /// plus optional manual percentage or fixed fee.
    public static func calculate(
        amount: Decimal,
        from: CurrencyCode,
        to: CurrencyCode,
        rateTable: ExchangeRateTable,
        manualRate: Decimal? = nil,
        feeMode: FXFeeMode = .none,
        sourceOverride: FXRateSource? = nil,
        rateDateOverride: String? = nil
    ) -> FXQuote {
        let safeAmount = max(Decimal(0), amount)
        let isManual = manualRate != nil && (manualRate ?? 0) > 0
        let appliedRate: Decimal = isManual ? manualRate! : rateTable.rate(from: from, to: to)
        let rateSource: FXRateSource = sourceOverride ?? (isManual ? .manual : .ecbReference)

        let feeInSource: Decimal
        let feeSummary: String?
        switch feeMode {
        case .none:
            feeInSource = 0
            feeSummary = nil
        case .percent(let pct) where pct > 0:
            feeInSource = safeAmount * (pct / Decimal(100))
            feeSummary = "\(Formatting.formatDecimal(pct, scale: 2))%"
        case .fixed(let fixed) where fixed > 0:
            feeInSource = min(safeAmount, fixed)
            feeSummary = Formatting.formatCurrency(fixed, currency: from)
        default:
            feeInSource = 0
            feeSummary = nil
        }

        let netSource = max(Decimal(0), safeAmount - feeInSource)
        let netTargetRaw = from == to ? safeAmount : (netSource * appliedRate)
        let netTarget = DecimalEngine.round(netTargetRaw, scale: to.defaultScale)
        let effectiveRate = safeAmount > 0 ? (netTargetRaw / safeAmount) : appliedRate

        return FXQuote(
            sourceAmount: safeAmount,
            sourceCurrency: from,
            targetCurrency: to,
            appliedRate: appliedRate,
            effectiveRate: effectiveRate,
            feeInSource: DecimalEngine.round(feeInSource, scale: from.defaultScale),
            netTargetAmount: netTarget,
            rateDate: rateDateOverride ?? rateTable.publicationDate,
            source: rateSource,
            feeSummary: feeSummary
        )
    }

    /// Creates a tape line with a frozen FX stamp so historical procurement conversions
    /// remain unchanged even after future ECB updates.
    public static func makeFrozenTapeLine(
        from quote: FXQuote,
        label: String? = nil
    ) -> TapeLine {
        let defaultLabel = "\(quote.sourceCurrency.rawValue)→\(quote.targetCurrency.rawValue) (\(quote.rateDate))"
        let stamp = FrozenFXStamp(
            sourceCurrency: quote.sourceCurrency,
            targetCurrency: quote.targetCurrency,
            sourceAmount: quote.sourceAmount,
            appliedRate: quote.appliedRate,
            rateDate: quote.rateDate,
            source: quote.source,
            feeSummary: quote.feeSummary
        )
        return TapeLine(
            label: label ?? defaultLabel,
            formula: NSDecimalNumber(decimal: quote.netTargetAmount).stringValue,
            format: .currency(quote.targetCurrency),
            fxStamp: stamp
        )
    }
}

public enum FXTimeframe: String, CaseIterable, Identifiable, Sendable {
    case week = "1W"
    case month = "1M"
    case quarter = "3M"
    case year = "1Y"

    public var id: String { rawValue }

    public var daysBack: Int {
        switch self {
        case .week: return 10
        case .month: return 30
        case .quarter: return 90
        case .year: return 365
        }
    }

    public func label(language: AppLanguage) -> String {
        switch (self, language) {
        case (.week, .hu): return "1H"
        case (.month, .hu): return "1HÓ"
        case (.quarter, .hu): return "3HÓ"
        case (.year, .hu): return "1ÉV"
        default: return rawValue
        }
    }
}

public struct FXHistoryPoint: Identifiable, Hashable, Sendable {
    public let id: String // ISO date yyyy-MM-dd
    public let dateString: String
    public let rate: Decimal

    public var doubleRate: Double {
        NSDecimalNumber(decimal: rate).doubleValue
    }

    public init(dateString: String, rate: Decimal) {
        self.id = dateString
        self.dateString = dateString
        self.rate = rate
    }
}

public struct FXChartSummary: Hashable, Sendable {
    public let points: [FXHistoryPoint]
    public let firstRate: Decimal
    public let latestRate: Decimal
    public let minRate: Decimal
    public let maxRate: Decimal
    public let avgRate: Decimal
    public let changeAbsolute: Decimal
    public let changePercent: Decimal
    public let isPositive: Bool
    /// true = no real ECB history loaded; UI must not show it as market data.
    public var isPlaceholder: Bool = false

    /// Normalized position (0.0 ... 1.0) of latestRate between minRate and maxRate.
    public var rangePosition: Double {
        let minD = NSDecimalNumber(decimal: minRate).doubleValue
        let maxD = NSDecimalNumber(decimal: maxRate).doubleValue
        let curD = NSDecimalNumber(decimal: latestRate).doubleValue
        guard maxD > minD else { return 0.5 }
        return min(1, max(0, (curD - minD) / (maxD - minD)))
    }

    public static func build(from points: [FXHistoryPoint]) -> FXChartSummary? {
        guard let first = points.first, let last = points.last else { return nil }
        var minR = first.rate
        var maxR = first.rate
        var sum = Decimal(0)
        for pt in points {
            if pt.rate < minR { minR = pt.rate }
            if pt.rate > maxR { maxR = pt.rate }
            sum += pt.rate
        }
        let avg = sum / Decimal(points.count)
        let diff = last.rate - first.rate
        let pct = first.rate > 0 ? (diff / first.rate) * Decimal(100) : 0
        return FXChartSummary(
            points: points,
            firstRate: first.rate,
            latestRate: last.rate,
            minRate: minR,
            maxRate: maxR,
            avgRate: avg,
            changeAbsolute: diff,
            changePercent: DecimalEngine.round(pct, scale: 2),
            isPositive: diff >= 0
        )
    }

    /// Placeholder when no real history is available (offline / same currency):
    /// a flat line at the current reference rate. Never invent price movement.
    public static func fallback(
        from: CurrencyCode,
        to: CurrencyCode,
        rateTable: ExchangeRateTable,
        timeframe: FXTimeframe
    ) -> FXChartSummary {
        let current = rateTable.rate(from: from, to: to)
        let pts = [
            FXHistoryPoint(dateString: rateTable.publicationDate, rate: current),
            FXHistoryPoint(dateString: rateTable.publicationDate, rate: current),
        ]
        var summary = FXChartSummary.build(from: pts)!
        summary.isPlaceholder = true
        return summary
    }
}

/// Fetches official ECB reference rates via Frankfurter (EUR base, published ~16:00 CET on business days).
public enum ECBReferenceClient {
    private struct FrankfurterResponse: Decodable {
        let date: String
        let rates: [String: Double]
    }

    private struct FrankfurterSeriesResponse: Decodable {
        let rates: [String: [String: Double]]
    }

    public static func fetchLatest() async throws -> ExchangeRateTable {
        let targets = CurrencyCode.allCases
            .filter { $0 != .EUR }
            .map(\.rawValue)
            .joined(separator: ",")
        let url = URL(string: "https://api.frankfurter.dev/v1/latest?from=EUR&to=\(targets)")!
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(FrankfurterResponse.self, from: data)
        var map: [CurrencyCode: Decimal] = [.EUR: Decimal(1)]
        for (k, v) in decoded.rates {
            if let code = CurrencyCode(rawValue: k), let dec = Decimal(string: String(v)) {
                map[code] = dec
            }
        }
        return ExchangeRateTable(perEUR: map, publicationDate: decoded.date)
    }

    public static func fetchHistory(
        from: CurrencyCode,
        to: CurrencyCode,
        timeframe: FXTimeframe
    ) async throws -> FXChartSummary {
        guard from != to else {
            return FXChartSummary.fallback(from: from, to: to, rateTable: .defaultFallback, timeframe: timeframe)
        }
        let calendar = Calendar(identifier: .gregorian)
        let endDate = Date()
        let startDate = calendar.date(byAdding: .day, value: -timeframe.daysBack, to: endDate) ?? endDate
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        let startStr = fmt.string(from: startDate)
        let endStr = fmt.string(from: endDate)

        let url = URL(string: "https://api.frankfurter.dev/v1/\(startStr)..\(endStr)?from=\(from.rawValue)&to=\(to.rawValue)")!
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(FrankfurterSeriesResponse.self, from: data)
        let points: [FXHistoryPoint] = decoded.rates
            .keys
            .sorted()
            .compactMap { dateKey in
                guard let val = decoded.rates[dateKey]?[to.rawValue],
                      let dec = Decimal(string: String(val)) else { return nil }
                return FXHistoryPoint(dateString: dateKey, rate: dec)
            }
        guard let summary = FXChartSummary.build(from: points) else {
            throw URLError(.cannotParseResponse)
        }
        return summary
    }
}
