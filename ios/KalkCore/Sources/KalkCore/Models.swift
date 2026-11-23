import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case hu
    case en

    public var displayName: String {
        switch self {
        case .hu: return "Magyar"
        case .en: return "English"
        }
    }
}

public enum CurrencyCode: String, Codable, CaseIterable, Identifiable, Sendable {
    case EUR, HUF, USD, GBP, CHF, PLN, CZK, RON, SEK, DKK

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .EUR: return "€"
        case .HUF: return "Ft"
        case .USD: return "$"
        case .GBP: return "£"
        case .CHF: return "CHF"
        case .PLN: return "zł"
        case .CZK: return "Kč"
        case .RON: return "lei"
        case .SEK: return "kr"
        case .DKK: return "kr"
        }
    }

    public var isSuffix: Bool {
        switch self {
        case .EUR, .USD, .GBP: return false
        case .HUF, .CHF, .PLN, .CZK, .RON, .SEK, .DKK: return true
        }
    }

    public var defaultScale: Int {
        switch self {
        case .HUF: return 0
        default: return 2
        }
    }

    public var flag: String {
        switch self {
        case .EUR: return "🇪🇺"
        case .HUF: return "🇭🇺"
        case .USD: return "🇺🇸"
        case .GBP: return "🇬🇧"
        case .CHF: return "🇨🇭"
        case .PLN: return "🇵🇱"
        case .CZK: return "🇨🇿"
        case .RON: return "🇷🇴"
        case .SEK: return "🇸🇪"
        case .DKK: return "🇩🇰"
        }
    }
}

public struct VATCountryPreset: Identifiable, Hashable, Sendable {
    public let id: String
    public let countryNameHU: String
    public let countryNameEN: String
    public let rates: [Decimal]

    public init(id: String, countryNameHU: String, countryNameEN: String, rates: [Decimal]) {
        self.id = id
        self.countryNameHU = countryNameHU
        self.countryNameEN = countryNameEN
        self.rates = rates
    }

    public static let europePresets: [VATCountryPreset] = [
        VATCountryPreset(id: "HU", countryNameHU: "Magyarország", countryNameEN: "Hungary", rates: [27, 18, 5]),
        VATCountryPreset(id: "DE", countryNameHU: "Németország", countryNameEN: "Germany", rates: [19, 7]),
        VATCountryPreset(id: "AT", countryNameHU: "Ausztria", countryNameEN: "Austria", rates: [20, 13, 10]),
        VATCountryPreset(id: "FR", countryNameHU: "Franciaország", countryNameEN: "France", rates: [20, 10, Decimal(string: "5.5")!]),
        VATCountryPreset(id: "ES", countryNameHU: "Spanyolország", countryNameEN: "Spain", rates: [21, 10, 4]),
        VATCountryPreset(id: "NL", countryNameHU: "Hollandia", countryNameEN: "Netherlands", rates: [21, 9]),
        VATCountryPreset(id: "CZ", countryNameHU: "Csehország", countryNameEN: "Czechia", rates: [21, 12]),
        VATCountryPreset(id: "PL", countryNameHU: "Lengyelország", countryNameEN: "Poland", rates: [23, 8, 5]),
        VATCountryPreset(id: "SK", countryNameHU: "Szlovákia", countryNameEN: "Slovakia", rates: [23, 19, 5]),
        VATCountryPreset(id: "RO", countryNameHU: "Románia", countryNameEN: "Romania", rates: [19, 9, 5]),
    ]
}

public enum LineFormat: Codable, Hashable, Sendable {
    case currency(CurrencyCode)
    case percent
    case number

    public var currencyCode: CurrencyCode? {
        if case let .currency(code) = self { return code }
        return nil
    }
}

public enum FXRateSource: String, Codable, Sendable {
    case ecbReference
    case manual
    case revolutLive
}

/// Immutable FX snapshot stamped onto a tape row so historical costs never drift
/// when new ECB reference rates arrive later.
public struct FrozenFXStamp: Codable, Hashable, Sendable {
    public let sourceCurrency: CurrencyCode
    public let targetCurrency: CurrencyCode
    public let sourceAmount: Decimal
    public let appliedRate: Decimal
    public let rateDate: String
    public let source: FXRateSource
    public let feeSummary: String?

    public init(
        sourceCurrency: CurrencyCode,
        targetCurrency: CurrencyCode,
        sourceAmount: Decimal,
        appliedRate: Decimal,
        rateDate: String,
        source: FXRateSource,
        feeSummary: String? = nil
    ) {
        self.sourceCurrency = sourceCurrency
        self.targetCurrency = targetCurrency
        self.sourceAmount = sourceAmount
        self.appliedRate = appliedRate
        self.rateDate = rateDate
        self.source = source
        self.feeSummary = feeSummary
    }
}

public struct TapeLine: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var label: String
    /// Raw formula string. References to other rows are stored as `@{<UUID>}`
    /// so renaming any row label never breaks downstream formulas.
    public var formula: String
    public var format: LineFormat
    public var fxStamp: FrozenFXStamp?
    public var isHighlightedResult: Bool

    public init(
        id: UUID = UUID(),
        label: String = "",
        formula: String = "",
        format: LineFormat = .currency(.HUF),
        fxStamp: FrozenFXStamp? = nil,
        isHighlightedResult: Bool = false
    ) {
        self.id = id
        self.label = label
        self.formula = formula
        self.format = format
        self.fxStamp = fxStamp
        self.isHighlightedResult = isHighlightedResult
    }
}

public struct CalcSheet: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var baseCurrency: CurrencyCode
    public var vatRate: Decimal
    public var lines: [TapeLine]
    public var isPinned: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        baseCurrency: CurrencyCode = .HUF,
        vatRate: Decimal = 27,
        lines: [TapeLine] = [],
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.baseCurrency = baseCurrency
        self.vatRate = vatRate
        self.lines = lines
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, title, baseCurrency, vatRate, lines, isPinned, createdAt, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.title = try c.decode(String.self, forKey: .title)
        self.baseCurrency = try c.decode(CurrencyCode.self, forKey: .baseCurrency)
        self.vatRate = try c.decode(Decimal.self, forKey: .vatRate)
        self.lines = try c.decode([TapeLine].self, forKey: .lines)
        self.isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        self.createdAt = try c.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try c.decode(Date.self, forKey: .updatedAt)
    }
}

public struct EvaluatedLine: Identifiable, Hashable, Sendable {
    public let line: TapeLine
    public let rawValue: Decimal?
    public let roundedValue: Decimal?
    public let error: String?

    public var id: UUID { line.id }
}

public struct ExchangeRateTable: Codable, Hashable, Sendable {
    /// Values represent how many units of currency equal 1 EUR (ECB base = EUR).
    public var perEUR: [CurrencyCode: Decimal]
    public var publicationDate: String

    public init(perEUR: [CurrencyCode: Decimal], publicationDate: String) {
        self.perEUR = perEUR
        self.publicationDate = publicationDate
    }

    /// Beépített pillanatkép: valódi EKB-referencia (frankfurter.dev, 2026-11-20).
    /// Csak addig használjuk, amíg nincs friss vagy gyorsítótárazott letöltés.
    public static let defaultFallback = ExchangeRateTable(
        perEUR: [
            .EUR: Decimal(1),
            .HUF: Decimal(string: "373.55")!,
            .USD: Decimal(string: "1.099")!,
            .GBP: Decimal(string: "0.83735")!,
            .CHF: Decimal(string: "0.9223")!,
            .PLN: Decimal(string: "4.4583")!,
            .CZK: Decimal(string: "24.469")!,
            .RON: Decimal(string: "5.3493")!,
            .SEK: Decimal(string: "11.2125")!,
            .DKK: Decimal(string: "7.4746")!,
        ],
        publicationDate: "2026-11-20"
    )

    /// Returns how many units of `to` equal 1 unit of `from`.
    public func rate(from: CurrencyCode, to: CurrencyCode) -> Decimal {
        if from == to { return 1 }
        guard let fromPerEur = perEUR[from], let toPerEur = perEUR[to], fromPerEur != 0 else {
            return 1
        }
        return toPerEur / fromPerEur
    }

    public func convert(_ amount: Decimal, from: CurrencyCode, to: CurrencyCode) -> Decimal {
        if from == to { return amount }
        return amount * rate(from: from, to: to)
    }
}
