import Foundation

/// Revolut magyar díjszabás — forrás: revolut.com/hu-HU/legal/{standard,plus,premium}-fees
/// (olvasva: 2026-11-23). A Revolut SAJÁT árfolyamot használ, ami nem azonos az EKB-referenciával:
/// ez a modell a díjakat pontosan, az árfolyamot csak becsléssel (EKB-közép) adja.
public enum RevolutPlan: String, CaseIterable, Identifiable, Codable, Sendable {
    case standard, plus, premium

    public static let sourceURL = "https://www.revolut.com/hu-HU/legal/standard-fees/"
    public static let verifiedOn = "2026-11-23"

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .standard: return "Standard"
        case .plus: return "Plus"
        case .premium: return "Premium+"
        }
    }

    /// Havi méltányos átváltási limit forintban (nil = nincs limit).
    public var monthlyLimitHUF: Decimal? {
        switch self {
        case .standard: return 350_000
        case .plus: return 1_050_000
        case .premium: return nil
        }
    }

    /// Limit feletti rész díja %.
    public var overLimitPercent: Decimal {
        switch self {
        case .standard: return 1
        case .plus: return Decimal(string: "0.5")!
        case .premium: return 0
        }
    }

    /// Hétvégi (NY péntek 17:00 – vasárnap 18:00) díj %. Premiumnál a díjoldal nem ír fix felárat.
    public var weekendPercent: Decimal {
        switch self {
        case .standard: return 1
        case .plus: return Decimal(string: "0.5")!
        case .premium: return 0
        }
    }

    /// Hétvége New York-i idő szerint: péntek 17:00-tól vasárnap 18:00-ig.
    public static func isWeekendWindow(_ date: Date = Date()) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let wd = cal.component(.weekday, from: date) // 1 = vasárnap … 7 = szombat
        let hour = cal.component(.hour, from: date)
        switch wd {
        case 6: return hour >= 17          // péntek 17:00-tól
        case 7: return true                // szombat
        case 1: return hour < 18           // vasárnap 18:00-ig
        default: return false
        }
    }
}

public struct RevolutFeeBreakdown: Hashable, Sendable {
    public let weekendFee: Decimal      // forrásdevizában
    public let overLimitFee: Decimal    // forrásdevizában
    public let isWeekend: Bool
    public let excessHUF: Decimal
    public var total: Decimal { weekendFee + overLimitFee }
}

public enum RevolutEstimator {
    /// - amount: átváltandó összeg forrásdevizában
    /// - amountInHUF: ugyanez forintban (a limit forintban értendő)
    /// - usedThisMonthHUF: e hónapban már átváltott összeg forintban
    public static func fees(
        plan: RevolutPlan,
        amount: Decimal,
        amountInHUF: Decimal,
        usedThisMonthHUF: Decimal,
        at date: Date = Date()
    ) -> RevolutFeeBreakdown {
        let weekend = RevolutPlan.isWeekendWindow(date)
        let weekendFee = weekend ? amount * plan.weekendPercent / 100 : 0

        var excessHUF: Decimal = 0
        if let limit = plan.monthlyLimitHUF, amountInHUF > 0 {
            let remaining = max(0, limit - max(0, usedThisMonthHUF))
            excessHUF = max(0, amountInHUF - remaining)
        }
        let excessShare = amountInHUF > 0 ? excessHUF / amountInHUF : 0
        let overLimitFee = amount * excessShare * plan.overLimitPercent / 100

        return RevolutFeeBreakdown(
            weekendFee: DecimalEngine.round(weekendFee, scale: 4),
            overLimitFee: DecimalEngine.round(overLimitFee, scale: 4),
            isWeekend: weekend,
            excessHUF: DecimalEngine.round(excessHUF, scale: 0)
        )
    }
}

// MARK: - Export

public enum SheetExport {
    /// Táblázatkezelőbe (Excel/Numbers/Sheets) importálható CSV, magyar Excelhez pontosvesszővel.
    public static func csv(_ sheet: CalcSheet, evaluated: [EvaluatedLine], language: AppLanguage) -> String {
        let hu = language == .hu
        let sep = hu ? ";" : ","
        func cell(_ s: String) -> String {
            let needs = s.contains(sep) || s.contains("\"") || s.contains("\n")
            return needs ? "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\"" : s
        }
        func num(_ d: Decimal?) -> String {
            guard let d else { return "" }
            let s = NSDecimalNumber(decimal: d).stringValue
            return hu ? s.replacingOccurrences(of: ".", with: ",") : s
        }
        var rows = [[hu ? "#" : "#", hu ? "Megnevezés" : "Label", hu ? "Képlet" : "Formula", hu ? "Érték" : "Value", hu ? "Egység" : "Unit"].joined(separator: sep)]
        for (i, e) in evaluated.enumerated() {
            let unit: String = {
                switch e.line.format {
                case .currency(let c): return c.rawValue
                case .percent: return "%"
                case .number: return ""
                }
            }()
            rows.append([
                String(i + 1),
                cell(e.line.label),
                cell(DecimalEngine.displayFormula(e.line.formula, lines: sheet.lines)),
                num(e.roundedValue),
                unit,
            ].joined(separator: sep))
        }
        return "\u{FEFF}" + rows.joined(separator: "\r\n") + "\r\n"
    }

    /// Üzenetbe/e-mailbe másolható, olvasható összefoglaló.
    public static func text(_ sheet: CalcSheet, evaluated: [EvaluatedLine], language: AppLanguage) -> String {
        var out = ["\(sheet.title)", String(repeating: "─", count: max(8, min(32, sheet.title.count)))]
        for e in evaluated {
            let label = e.line.label.isEmpty ? DecimalEngine.displayFormula(e.line.formula, lines: sheet.lines) : e.line.label
            let value = Formatting.formatLineValue(e, language: language)
            out.append(e.line.isHighlightedResult ? "▶ \(label): \(value)" : "  \(label): \(value)")
        }
        out.append("")
        out.append("KALK")
        return out.joined(separator: "\n")
    }
}

// MARK: - Revolut élő árfolyam (a revolut.com nyilvános valutaváltó oldalának végpontja)

/// FIGYELEM: nem hivatalos, nem dokumentált végpont — a Revolut bármikor megváltoztathatja.
/// Hiba esetén a hívó az EKB-becslésre esik vissza.
public struct RevolutLiveQuote: Hashable, Sendable {
    public let from: CurrencyCode
    public let to: CurrencyCode
    /// 1 `from` = rate `to`
    public let rate: Decimal
    public let fetchedAt: Date
    /// Csomagonkénti díj a forrásdevizában (a végpont jellemzően csak a Standardot adja).
    public let planFees: [String: Decimal]
}

public enum RevolutLiveClient {
    private struct Response: Decodable {
        struct Rate: Decodable { let rate: Double; let timestamp: Double? }
        struct Money: Decodable { let amount: Double; let currency: String }
        struct Fees: Decodable { let total: Money? }
        struct Plan: Decodable { let id: String; let fees: Fees? }
        let rate: Rate
        let plans: [Plan]?
    }

    public static func fetch(from: CurrencyCode, to: CurrencyCode, amount: Decimal, language: AppLanguage) async throws -> RevolutLiveQuote {
        let safe = max(amount, 1)
        let minor = NSDecimalNumber(decimal: DecimalEngine.round(safe * 100, scale: 0)).int64Value
        var comps = URLComponents(string: "https://www.revolut.com/api/exchange/quote")!
        comps.queryItems = [
            URLQueryItem(name: "amount", value: String(minor)),
            URLQueryItem(name: "country", value: "HU"),
            URLQueryItem(name: "fromCurrency", value: from.rawValue),
            URLQueryItem(name: "isRecipientAmount", value: "false"),
            URLQueryItem(name: "toCurrency", value: to.rawValue),
        ]
        var req = URLRequest(url: comps.url!, timeoutInterval: 10)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(language == .hu ? "hu-HU,hu;q=0.9" : "en-GB,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard decoded.rate.rate > 0, let rate = Decimal(string: String(decoded.rate.rate)) else {
            throw URLError(.cannotParseResponse)
        }
        var fees: [String: Decimal] = [:]
        for plan in decoded.plans ?? [] {
            if let total = plan.fees?.total, let d = Decimal(string: String(total.amount)) {
                fees[plan.id.uppercased()] = d / 100
            }
        }
        let ts = decoded.rate.timestamp.map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date()
        return RevolutLiveQuote(from: from, to: to, rate: rate, fetchedAt: ts, planFees: fees)
    }
}
