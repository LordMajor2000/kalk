import Foundation

public enum TemplateCategory: String, CaseIterable, Identifiable, Sendable {
    case hospitality, business, webshop, everyday

    public var id: String { rawValue }

    public func title(_ lang: AppLanguage) -> String {
        let hu = lang == .hu
        switch self {
        case .hospitality: return hu ? "Vendéglátás" : "Hospitality"
        case .business: return hu ? "Vállalkozás" : "Business"
        case .webshop: return hu ? "Webshop" : "E-commerce"
        case .everyday: return hu ? "Hétköznapi" : "Everyday"
        }
    }
}

public enum SheetTemplate: String, CaseIterable, Identifiable, Sendable {
    case blank
    case webshopPricing
    case restaurantFoodCost
    case menuPricing
    case dailyClose
    case tipSplit
    case inventory
    case invoice
    case marginMarkup
    case breakEven
    case adBudget
    case tripSplit
    case shoppingList

    public var id: String { rawValue }

    public func makeSheet(
        currency: CurrencyCode,
        vatRate: Decimal,
        language: AppLanguage
    ) -> CalcSheet {
        switch self {
        case .blank:
            return CalcSheet(
                title: language == .hu ? "Új lap" : "New Sheet",
                baseCurrency: currency,
                vatRate: vatRate,
                lines: []
            )

        case .webshopPricing:
            return makeWebshopSheet(currency: currency, vatRate: vatRate, language: language)

        case .restaurantFoodCost:
            return makeRestaurantSheet(currency: currency, vatRate: vatRate, language: language)

        default:
            return makeExtraSheet(currency: currency, vatRate: vatRate, language: language)
        }
    }

    private func makeWebshopSheet(
        currency: CurrencyCode,
        vatRate: Decimal,
        language: AppLanguage
    ) -> CalcSheet {
        let isHUF = currency == .HUF
        let grossPrice = isHUF ? "19990" : "49.90"
        let costNet = isHUF ? "6800" : "16.50"
        let packaging = isHUF ? "450" : "1.20"
        let shipping = isHUF ? "1490" : "3.90"

        let idGross = UUID()
        let idNet = UUID()
        let idVat = UUID()
        let idCost = UUID()
        let idPack = UUID()
        let idShip = UUID()
        let idPay = UUID()
        let idMargin = UUID()
        let idMarginPct = UUID()

        let t = DecimalEngine.token

        let lines: [TapeLine] = [
            TapeLine(
                id: idGross,
                label: language == .hu ? "Bruttó eladási ár" : "Gross selling price",
                formula: grossPrice,
                format: .currency(currency)
            ),
            TapeLine(
                id: idNet,
                label: language == .hu ? "Nettó árbevétel" : "Net revenue",
                formula: "\(t(idGross)) / (1 + vat%)",
                format: .currency(currency)
            ),
            TapeLine(
                id: idVat,
                label: language == .hu ? "ÁFA összege" : "VAT amount",
                formula: "\(t(idGross)) - \(t(idNet))",
                format: .currency(currency)
            ),
            TapeLine(
                id: idCost,
                label: language == .hu ? "Nettó beszerzés" : "Net product cost",
                formula: costNet,
                format: .currency(currency)
            ),
            TapeLine(
                id: idPack,
                label: language == .hu ? "Csomagolás" : "Packaging",
                formula: packaging,
                format: .currency(currency)
            ),
            TapeLine(
                id: idShip,
                label: language == .hu ? "Rád eső szállítás" : "Seller shipping",
                formula: shipping,
                format: .currency(currency)
            ),
            TapeLine(
                id: idPay,
                label: language == .hu ? "Fizetési díj (1,9%)" : "Payment fee (1.9%)",
                formula: "\(t(idGross)) * 1.9%",
                format: .currency(currency)
            ),
            TapeLine(
                id: idMargin,
                label: language == .hu ? "Eladásonkénti fedezet" : "Contribution margin",
                formula: "\(t(idNet)) - \(t(idCost)) - \(t(idPack)) - \(t(idShip)) - \(t(idPay))",
                format: .currency(currency),
                isHighlightedResult: true
            ),
            TapeLine(
                id: idMarginPct,
                label: language == .hu ? "Fedezeti arány" : "Margin ratio",
                formula: "(\(t(idMargin)) / \(t(idNet))) * 100",
                format: .percent,
                isHighlightedResult: true
            ),
        ]

        return CalcSheet(
            title: language == .hu ? "Webshop árazás" : "Webshop Pricing",
            baseCurrency: currency,
            vatRate: vatRate,
            lines: lines
        )
    }

    private func makeRestaurantSheet(
        currency: CurrencyCode,
        vatRate: Decimal,
        language: AppLanguage
    ) -> CalcSheet {
        let isHUF = currency == .HUF
        let recipeCost = isHUF ? "6400" : "18.40"
        let portions = "4"
        let menuPrice = isHUF ? "4990" : "14.90"

        let idRecipe = UUID()
        let idPortions = UUID()
        let idPerPortion = UUID()
        let idMenuGross = UUID()
        let idMenuNet = UUID()
        let idFoodCostPct = UUID()
        let idRemaining = UUID()

        let t = DecimalEngine.token

        let lines: [TapeLine] = [
            TapeLine(
                id: idRecipe,
                label: language == .hu ? "Recept alapanyagköltség" : "Recipe ingredient cost",
                formula: recipeCost,
                format: .currency(currency)
            ),
            TapeLine(
                id: idPortions,
                label: language == .hu ? "Adagszám" : "Portions",
                formula: portions,
                format: .number
            ),
            TapeLine(
                id: idPerPortion,
                label: language == .hu ? "Alapanyag / adag" : "Cost per portion",
                formula: "\(t(idRecipe)) / \(t(idPortions))",
                format: .currency(currency)
            ),
            TapeLine(
                id: idMenuGross,
                label: language == .hu ? "Bruttó étlapár" : "Gross menu price",
                formula: menuPrice,
                format: .currency(currency)
            ),
            TapeLine(
                id: idMenuNet,
                label: language == .hu ? "Nettó étlapár" : "Net menu price",
                formula: "\(t(idMenuGross)) / (1 + vat%)",
                format: .currency(currency)
            ),
            TapeLine(
                id: idFoodCostPct,
                label: language == .hu ? "Alapanyagköltség aránya" : "Food cost ratio",
                formula: "(\(t(idPerPortion)) / \(t(idMenuNet))) * 100",
                format: .percent,
                isHighlightedResult: true
            ),
            TapeLine(
                id: idRemaining,
                label: language == .hu ? "Alapanyag után marad" : "After food cost",
                formula: "\(t(idMenuNet)) - \(t(idPerPortion))",
                format: .currency(currency),
                isHighlightedResult: true
            ),
        ]

        return CalcSheet(
            title: language == .hu ? "Éttermi önköltség" : "Restaurant Food Cost",
            baseCurrency: currency,
            vatRate: vatRate,
            lines: lines
        )
    }
}
