import Foundation

// MARK: - Sablontár metaadatok (cím, leírás, ikon, kategória)

extension SheetTemplate {
    public var category: TemplateCategory {
        switch self {
        case .restaurantFoodCost, .menuPricing, .dailyClose, .tipSplit, .inventory: return .hospitality
        case .invoice, .marginMarkup, .breakEven: return .business
        case .webshopPricing, .adBudget: return .webshop
        case .blank, .tripSplit, .shoppingList: return .everyday
        }
    }

    /// SF Symbol név.
    public var symbol: String {
        switch self {
        case .blank: return "plus"
        case .webshopPricing: return "bag"
        case .restaurantFoodCost: return "fork.knife"
        case .menuPricing: return "menucard"
        case .dailyClose: return "banknote"
        case .tipSplit: return "person.3"
        case .inventory: return "shippingbox"
        case .invoice: return "doc.text"
        case .marginMarkup: return "percent"
        case .breakEven: return "chart.line.uptrend.xyaxis"
        case .adBudget: return "megaphone"
        case .tripSplit: return "airplane"
        case .shoppingList: return "cart"
        }
    }

    public func title(_ lang: AppLanguage) -> String {
        let hu = lang == .hu
        switch self {
        case .blank: return hu ? "Üres lap" : "Blank sheet"
        case .webshopPricing: return hu ? "Webshop árazás" : "Webshop pricing"
        case .restaurantFoodCost: return hu ? "Recept önköltség" : "Recipe food cost"
        case .menuPricing: return hu ? "Étlapár-tervező" : "Menu price planner"
        case .dailyClose: return hu ? "Napi kasszazárás" : "Daily cash-up"
        case .tipSplit: return hu ? "Borravaló-elosztás" : "Tip split"
        case .inventory: return hu ? "Leltár / készlet" : "Stock count"
        case .invoice: return hu ? "Számla ÁFÁ-val" : "Invoice with VAT"
        case .marginMarkup: return hu ? "Árrés és felár" : "Margin & markup"
        case .breakEven: return hu ? "Fedezeti pont" : "Break-even"
        case .adBudget: return hu ? "Hirdetési keret" : "Ad budget (ROAS)"
        case .tripSplit: return hu ? "Közös utazás" : "Trip cost split"
        case .shoppingList: return hu ? "Bevásárlólista" : "Shopping list"
        }
    }

    public func subtitle(_ lang: AppLanguage) -> String {
        let hu = lang == .hu
        switch self {
        case .blank: return hu ? "Tiszta szalag, gyors számoláshoz" : "Clean tape for quick maths"
        case .webshopPricing: return hu ? "Mennyi marad egy eladáson?" : "What's left per sale?"
        case .restaurantFoodCost: return hu ? "Adagköltség és alapanyag-arány" : "Portion cost & food cost %"
        case .menuPricing: return hu ? "Cél-arányból javasolt étlapár" : "Menu price from target food cost"
        case .dailyClose: return hu ? "Készpénz, kártya, SZÉP – napi forgalom" : "Cash, card, vouchers – daily takings"
        case .tipSplit: return hu ? "Közös borravaló igazságosan" : "Pooled tips, fairly"
        case .inventory: return hu ? "Mennyiség × egységár, készletérték" : "Qty × unit cost, stock value"
        case .invoice: return hu ? "Tételek, nettó, ÁFA, bruttó" : "Items, net, VAT, gross"
        case .marginMarkup: return hu ? "Árrés % vs. felár % egy pillantásra" : "Margin % vs markup % at a glance"
        case .breakEven: return hu ? "Hány vendég kell havonta?" : "How many customers a month?"
        case .adBudget: return hu ? "Mennyit költhetsz egy rendelésre?" : "Max ad spend per order"
        case .tripSplit: return hu ? "Több devizás költség, fejenként" : "Multi-currency costs per person"
        case .shoppingList: return hu ? "Gyors lista, végösszeggel" : "Quick list with a total"
        }
    }

    public static func templates(in category: TemplateCategory) -> [SheetTemplate] {
        allCases.filter { $0.category == category }
    }

    /// Ajánlott ÁFA-kulcs: magyar vendéglátásban a helyben fogyasztott étel/alkoholmentes ital 5%.
    public func suggestedVAT(currency: CurrencyCode, fallback: Decimal) -> Decimal {
        guard currency == .HUF else { return fallback }
        switch self {
        case .restaurantFoodCost, .menuPricing, .dailyClose: return 5
        default: return fallback
        }
    }
}

// MARK: - Sablon-építő

private struct TapeBuilder {
    var lines: [TapeLine] = []

    @discardableResult
    mutating func add(_ label: String, _ formula: String, _ format: LineFormat, highlight: Bool = false) -> String {
        let line = TapeLine(label: label, formula: formula, format: format, isHighlightedResult: highlight)
        lines.append(line)
        return DecimalEngine.token(for: line.id)
    }
}

extension SheetTemplate {
    func makeExtraSheet(currency c: CurrencyCode, vatRate: Decimal, language: AppLanguage) -> CalcSheet {
        let hu = language == .hu
        let huf = c == .HUF
        func v(_ hufValue: String, _ other: String) -> String { huf ? hufValue : other }
        let money = LineFormat.currency(c)
        var b = TapeBuilder()

        switch self {
        case .menuPricing:
            let portion = b.add(hu ? "Alapanyag / adag" : "Ingredients per portion", v("1350", "4.20"), money)
            let target = b.add(hu ? "Cél alapanyag-arány" : "Target food cost", "30", .percent)
            let net = b.add(hu ? "Javasolt nettó ár" : "Suggested net price", "\(portion) / (\(target) / 100)", money)
            b.add(hu ? "Javasolt bruttó étlapár" : "Suggested gross menu price", "\(net) * (1 + vat%)", money, highlight: true)
            let actual = b.add(hu ? "Jelenlegi bruttó étlapár" : "Current gross menu price", v("4490", "13.90"), money)
            b.add(hu ? "Jelenlegi alapanyag-arány" : "Current food cost", "\(portion) / (\(actual) / (1 + vat%)) * 100", .percent, highlight: true)

        case .dailyClose:
            let drawer = b.add(hu ? "Készpénz a kasszában" : "Cash in drawer", v("186400", "520"), money)
            let float = b.add(hu ? "Nyitó váltópénz" : "Opening float", v("30000", "100"), money)
            let cash = b.add(hu ? "Készpénzes forgalom" : "Cash takings", "\(drawer) - \(float)", money)
            let card = b.add(hu ? "Bankkártya" : "Card", v("412900", "1180"), money)
            let voucher = b.add(hu ? "SZÉP-kártya" : "Meal vouchers", v("58000", "160"), money)
            let gross = b.add(hu ? "Napi bruttó forgalom" : "Gross daily takings", "\(cash) + \(card) + \(voucher)", money, highlight: true)
            b.add(hu ? "Napi nettó forgalom" : "Net daily takings", "\(gross) / (1 + vat%)", money, highlight: true)
            b.add(hu ? "Kártyás arány" : "Card share", "(\(card) + \(voucher)) / \(gross) * 100", .percent)

        case .tipSplit:
            let total = b.add(hu ? "Összes borravaló" : "Total tips", v("48000", "160"), money)
            let people = b.add(hu ? "Létszám" : "Staff", "6", .number)
            b.add(hu ? "Fejenként" : "Per person", "\(total) / \(people)", money, highlight: true)

        case .inventory:
            b.add(hu ? "Liszt (kg)" : "Flour (kg)", v("25 * 320", "25 * 0.85"), money)
            b.add(hu ? "Tej (l)" : "Milk (l)", v("18 * 390", "18 * 1.05"), money)
            b.add(hu ? "Olívaolaj (l)" : "Olive oil (l)", v("6 * 3890", "6 * 10.40"), money)
            b.add(hu ? "Mozzarella (kg)" : "Mozzarella (kg)", v("8 * 2950", "8 * 7.90"), money)
            b.add(hu ? "Készletérték (nettó)" : "Stock value (net)", "sum", money, highlight: true)

        case .invoice:
            b.add(hu ? "Tétel 1 – 3 óra tanácsadás" : "Item 1 – 3 h consulting", v("3 * 18000", "3 * 60"), money)
            b.add(hu ? "Tétel 2 – anyag" : "Item 2 – materials", v("42500", "140"), money)
            let net = b.add(hu ? "Nettó összesen" : "Net total", "sum", money)
            let vat = b.add(hu ? "ÁFA" : "VAT", "\(net) * vat%", money)
            b.add(hu ? "Bruttó végösszeg" : "Gross total", "\(net) + \(vat)", money, highlight: true)

        case .marginMarkup:
            let cost = b.add(hu ? "Beszerzési ár (nettó)" : "Purchase cost (net)", v("4200", "12"), money)
            let gross = b.add(hu ? "Eladási ár (bruttó)" : "Selling price (gross)", v("7990", "24.90"), money)
            let net = b.add(hu ? "Eladási ár (nettó)" : "Selling price (net)", "\(gross) / (1 + vat%)", money)
            let profit = b.add(hu ? "Árrés (összeg)" : "Gross profit", "\(net) - \(cost)", money)
            b.add(hu ? "Árrés % (eladási árból)" : "Margin % (of price)", "\(profit) / \(net) * 100", .percent, highlight: true)
            b.add(hu ? "Felár % (beszerzésre)" : "Markup % (on cost)", "\(profit) / \(cost) * 100", .percent, highlight: true)

        case .breakEven:
            let fixed = b.add(hu ? "Havi fix költség" : "Monthly fixed costs", v("2400000", "6800"), money)
            let ticket = b.add(hu ? "Átlagos bruttó blokk" : "Average gross ticket", v("6500", "19"), money)
            let variable = b.add(hu ? "Változó költség / blokk (nettó)" : "Variable cost per ticket (net)", v("1900", "5.50"), money)
            let contribution = b.add(hu ? "Fedezet / blokk" : "Contribution per ticket", "\(ticket) / (1 + vat%) - \(variable)", money)
            let perMonth = b.add(hu ? "Szükséges vendég / hó" : "Customers needed / month", "\(fixed) / \(contribution)", .number, highlight: true)
            let days = b.add(hu ? "Nyitvatartási nap / hó" : "Open days / month", "26", .number)
            b.add(hu ? "Szükséges vendég / nap" : "Customers needed / day", "\(perMonth) / \(days)", .number, highlight: true)

        case .adBudget:
            let basket = b.add(hu ? "Átlagos bruttó kosárérték" : "Average gross order", v("18900", "54"), money)
            let margin = b.add(hu ? "Fedezet / rendelés" : "Contribution per order", v("5200", "15"), money)
            b.add(hu ? "Max. hirdetési költség / rendelés" : "Max ad cost per order", "\(margin)", money, highlight: true)
            b.add(hu ? "Megtérülési ROAS" : "Break-even ROAS", "\(basket) / \(margin)", .number, highlight: true)

        case .tripSplit:
            b.add(hu ? "Szállás (3 éj)" : "Hotel (3 nights)", "185 * 3", .currency(.EUR))
            b.add(hu ? "Repülőjegy" : "Flights", v("48500 * 4", "120 * 4"), money)
            b.add(hu ? "Bérautó" : "Car rental", "210", .currency(.EUR))
            let total = b.add(hu ? "Összesen" : "Total", "sum", money, highlight: true)
            let people = b.add(hu ? "Létszám" : "People", "4", .number)
            b.add(hu ? "Fejenként" : "Per person", "\(total) / \(people)", money, highlight: true)

        case .shoppingList:
            b.add(hu ? "Paradicsom" : "Tomatoes", v("4 * 890", "4 * 2.40"), money)
            b.add(hu ? "Kenyér" : "Bread", v("2 * 990", "2 * 2.80"), money)
            b.add(hu ? "Kávé" : "Coffee", v("3490", "9.90"), money)
            b.add(hu ? "Összesen" : "Total", "sum", money, highlight: true)

        case .blank, .webshopPricing, .restaurantFoodCost:
            break
        }

        return CalcSheet(title: title(language), baseCurrency: c, vatRate: vatRate, lines: b.lines)
    }
}

// MARK: - Gyors bevitel („liszt 12x450” → címke + képlet)

public enum QuickEntry {
    /// Egy sorból címkét és képletet választ le. A szám vagy zárójel előtti szavak a címke.
    /// `x`, `X`, `×` számok között szorzásnak számít. Üres/értelmetlen bemenetre nil.
    public static func parse(_ raw: String) -> (label: String, formula: String)? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let chars = Array(text)
        let exprChars = Set("0123456789.,+-*/xX×÷()% ")
        // Az első szóeleje, ahonnan a sor VÉGÉIG csak képlet-karakter jön (így az „1l”, „500g” a címkében marad).
        var splitIndex: Int? = nil
        for i in chars.indices where i == 0 || chars[i - 1] == " " {
            let rest = chars[i...]
            if rest.allSatisfy({ exprChars.contains($0) }), rest.contains(where: { $0.isNumber }),
               rest.first.map({ $0.isNumber || $0 == "(" || $0 == "-" || $0 == "+" }) == true {
                splitIndex = i
                break
            }
        }
        guard let idx = splitIndex else { return nil }

        let label = String(chars[..<idx]).trimmingCharacters(in: .whitespaces)
        var formula = String(chars[idx...]).trimmingCharacters(in: .whitespaces)
        if let rx = try? NSRegularExpression(pattern: #"(?<=[0-9)])\s*[xX×]\s*(?=[0-9(])"#) {
            formula = rx.stringByReplacingMatches(in: formula, range: NSRange(formula.startIndex..., in: formula), withTemplate: " * ")
        }
        formula = formula.replacingOccurrences(of: "÷", with: "/")
        return (label, formula)
    }
}
