import Foundation
import AppIntents
import WidgetKit
import KalkCore

// MARK: - AppEnum Wrappers for Siri & Shortcuts

enum ShortcutCurrency: String, AppEnum {
    case HUF, EUR, USD, GBP, CHF, PLN, CZK, RON, SEK, DKK

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Deviza")
    static let caseDisplayRepresentations: [ShortcutCurrency: DisplayRepresentation] = [
        .HUF: "HUF (Ft)",
        .EUR: "EUR (€)",
        .USD: "USD ($)",
        .GBP: "GBP (£)",
        .CHF: "CHF",
        .PLN: "PLN (zł)",
        .CZK: "CZK (Kč)",
        .RON: "RON (lei)",
        .SEK: "SEK (kr)",
        .DKK: "DKK (kr)",
    ]

    var coreCode: CurrencyCode {
        CurrencyCode(rawValue: rawValue) ?? .HUF
    }
}

enum ShortcutVATDirection: String, AppEnum {
    case add
    case strip

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "ÁFA irány")
    static let caseDisplayRepresentations: [ShortcutVATDirection: DisplayRepresentation] = [
        .add: "Bruttó (+ÁFA)",
        .strip: "Nettósítás (−ÁFA)",
    ]
}

// MARK: - 1. Quick Decimal Calculation Intent

struct CalculateExpressionIntent: AppIntent {
    static let title: LocalizedStringResource = "Számolás KALK-kal"
    static let description = IntentDescription("Kiszámít egy matematikai képletet pontos Decimal motorral.")
    static let openAppWhenRun = false

    @Parameter(title: "Képlet", requestValueDialog: IntentDialog("Mit számoljak ki?"))
    var expression: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let probe = CalcSheet(title: "", lines: [TapeLine(formula: expression, format: .number)])
        guard let evaluated = DecimalEngine.evaluate(sheet: probe).first,
              let value = evaluated.roundedValue else {
            return .result(value: "", dialog: "Nem sikerült kiszámolni: \(expression)")
        }
        let formatted = Formatting.formatDecimal(value, scale: 2, decimalSeparator: ",")
        return .result(value: formatted, dialog: "\(formatted)")
    }
}

// MARK: - 2. VAT (+ÁFA / Nettósítás) Intent

struct VATCalculationIntent: AppIntent {
    static let title: LocalizedStringResource = "ÁFA számítás KALK-kal"
    static let description = IntentDescription("Kiszámítja a bruttó vagy nettó összeget a megadott ÁFA-kulccsal.")
    static let openAppWhenRun = false

    @Parameter(title: "Összeg", requestValueDialog: IntentDialog("Mennyi az összeg?"))
    var amount: Double

    @Parameter(title: "Művelet", default: .add)
    var direction: ShortcutVATDirection

    @Parameter(title: "ÁFA kulcs (%)", default: 27)
    var vatRate: Double

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let amt = Decimal(string: String(amount), locale: Locale(identifier: "en_US_POSIX")) ?? 0
        let rate = Decimal(string: String(vatRate), locale: Locale(identifier: "en_US_POSIX")) ?? 27
        let factor = Decimal(1) + (rate / Decimal(100))
        let result = direction == .add ? (amt * factor) : (amt / factor)
        let formatted = Formatting.formatDecimal(result, scale: 2, decimalSeparator: ",")
        let label = direction == .add ? "Bruttó" : "Nettó"
        return .result(value: formatted, dialog: "\(label) (\(Int(vatRate))%): \(formatted)")
    }
}

// MARK: - 3. Currency Conversion Intent

struct ConvertCurrencyIntent: AppIntent {
    static let title: LocalizedStringResource = "Devizaátváltás KALK-kal"
    static let description = IntentDescription("Átvált egy összeget az aktuális EKB referenciaárfolyamon.")
    static let openAppWhenRun = false

    @Parameter(title: "Összeg", requestValueDialog: IntentDialog("Mennyit váltsak át?"))
    var amount: Double

    @Parameter(title: "Miből", default: .EUR)
    var from: ShortcutCurrency

    @Parameter(title: "Mibe", default: .HUF)
    var to: ShortcutCurrency

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let rates: ExchangeRateTable
        if let data = UserDefaults.standard.data(forKey: "kalk.ecbRates.v1"),
           let cached = try? JSONDecoder().decode(ExchangeRateTable.self, from: data) {
            rates = cached
        } else {
            rates = .defaultFallback
        }
        let decAmt = Decimal(string: String(amount), locale: Locale(identifier: "en_US_POSIX")) ?? 0
        let quote = FXEngine.calculate(amount: decAmt, from: from.coreCode, to: to.coreCode, rateTable: rates)
        let formatted = Formatting.formatCurrency(quote.netTargetAmount, currency: to.coreCode, decimalSeparator: ",")
        return .result(value: formatted, dialog: "\(formatted) (EKB \(quote.rateDate))")
    }
}

// MARK: - 4. Add Line to Active Sheet Intent

struct AddLineToSheetIntent: AppIntent {
    static let title: LocalizedStringResource = "Tétel hozzáadása a KALK szalagra"
    static let description = IntentDescription("Hozzáad egy új elnevezett sort az aktív KALK laphoz és frissíti az eredményt.")
    static let openAppWhenRun = false

    @Parameter(title: "Sor neve", requestValueDialog: IntentDialog("Mi legyen a tétel neve?"))
    var label: String

    @Parameter(title: "Összeg vagy képlet", requestValueDialog: IntentDialog("Mennyi az összeg vagy képlet?"))
    var formula: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let repo = SheetRepository()
        var sheets = repo.loadSheets(defaultLanguage: .hu)
        guard !sheets.isEmpty else {
            return .result(value: "", dialog: "Nincs elérhető KALK lap.")
        }

        var sheet = sheets[0]
        let newLine = TapeLine(label: label, formula: formula, format: .currency(sheet.baseCurrency))
        let idx = DecimalEngine.insertionIndexForNewItem(in: sheet.lines, newLine: newLine)
        sheet.lines.insert(newLine, at: idx)
        sheet.updatedAt = Date()
        sheets[0] = sheet

        repo.saveSheets(sheets)
        let deleted = repo.loadDeletedIDs()
        _ = CloudSyncCoordinator().push(sheets: sheets, deletedIDs: deleted)

        let snap = WidgetSnapshotStore.build(sheet: sheet, rates: .defaultFallback, language: .hu)
        WidgetSnapshotStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()

        return .result(
            value: snap.mainValue,
            dialog: "Hozzáadva a(z) \(sheet.title) laphoz. Új eredmény: \(snap.mainValue)."
        )
    }
}

// MARK: - App Shortcuts Provider (Siri & Spotlight Discovery)

struct KalkAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CalculateExpressionIntent(),
            phrases: [
                "Számolj a \(.applicationName) appal",
                "Calculate with \(.applicationName)",
            ],
            shortTitle: "Számolás",
            systemImageName: "plus.forwardslash.minus"
        )
        AppShortcut(
            intent: VATCalculationIntent(),
            phrases: [
                "ÁFA számítás \(.applicationName)",
                "Calculate VAT with \(.applicationName)",
            ],
            shortTitle: "ÁFA számítás",
            systemImageName: "percent"
        )
        AppShortcut(
            intent: ConvertCurrencyIntent(),
            phrases: [
                "Árfolyam átváltás \(.applicationName)",
                "Convert currency with \(.applicationName)",
            ],
            shortTitle: "Devizaátváltás",
            systemImageName: "arrow.left.arrow.right"
        )
        AppShortcut(
            intent: AddLineToSheetIntent(),
            phrases: [
                "Új tétel a \(.applicationName) szalagra",
                "Add line to \(.applicationName)",
            ],
            shortTitle: "Új szalag tétel",
            systemImageName: "list.bullet.rectangle"
        )
    }
}
