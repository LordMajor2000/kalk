package eu.kalkapp.kalk.engine

import java.math.BigDecimal

enum class TemplateCategory {
    HOSPITALITY, BUSINESS, WEBSHOP, EVERYDAY;

    fun title(lang: AppLanguage): String = when (this) {
        HOSPITALITY -> if (lang == AppLanguage.HU) "Vendéglátás" else "Hospitality"
        BUSINESS -> if (lang == AppLanguage.HU) "Vállalkozás" else "Business"
        WEBSHOP -> if (lang == AppLanguage.HU) "Webshop" else "E-commerce"
        EVERYDAY -> if (lang == AppLanguage.HU) "Hétköznapi" else "Everyday"
    }
}

enum class SheetTemplate(val category: TemplateCategory, val badgeGlyph: String) {
    BLANK(TemplateCategory.EVERYDAY, "+"),
    WEBSHOP_PRICING(TemplateCategory.WEBSHOP, "WB"),
    RESTAURANT_FOOD_COST(TemplateCategory.HOSPITALITY, "RC"),
    MENU_PRICING(TemplateCategory.HOSPITALITY, "ÉT"),
    DAILY_CLOSE(TemplateCategory.HOSPITALITY, "KZ"),
    TIP_SPLIT(TemplateCategory.HOSPITALITY, "BV"),
    INVENTORY(TemplateCategory.HOSPITALITY, "LT"),
    INVOICE(TemplateCategory.BUSINESS, "SZ"),
    MARGIN_MARKUP(TemplateCategory.BUSINESS, "%"),
    BREAK_EVEN(TemplateCategory.BUSINESS, "FP"),
    AD_BUDGET(TemplateCategory.WEBSHOP, "AD"),
    TRIP_SPLIT(TemplateCategory.EVERYDAY, "UT"),
    SHOPPING_LIST(TemplateCategory.EVERYDAY, "BL");

    fun title(lang: AppLanguage): String {
        val hu = lang == AppLanguage.HU
        return when (this) {
            BLANK -> if (hu) "Üres lap" else "Blank sheet"
            WEBSHOP_PRICING -> if (hu) "Webshop árazás" else "Webshop pricing"
            RESTAURANT_FOOD_COST -> if (hu) "Recept önköltség" else "Recipe food cost"
            MENU_PRICING -> if (hu) "Étlapár-tervező" else "Menu price planner"
            DAILY_CLOSE -> if (hu) "Napi kasszazárás" else "Daily cash-up"
            TIP_SPLIT -> if (hu) "Borravaló-elosztás" else "Tip split"
            INVENTORY -> if (hu) "Leltár / készlet" else "Stock count"
            INVOICE -> if (hu) "Számla ÁFÁ-val" else "Invoice with VAT"
            MARGIN_MARKUP -> if (hu) "Árrés és felár" else "Margin & markup"
            BREAK_EVEN -> if (hu) "Fedezeti pont" else "Break-even"
            AD_BUDGET -> if (hu) "Hirdetési keret" else "Ad budget (ROAS)"
            TRIP_SPLIT -> if (hu) "Közös utazás" else "Trip cost split"
            SHOPPING_LIST -> if (hu) "Bevásárlólista" else "Shopping list"
        }
    }

    fun subtitle(lang: AppLanguage): String {
        val hu = lang == AppLanguage.HU
        return when (this) {
            BLANK -> if (hu) "Tiszta szalag, gyors számoláshoz" else "Clean tape for quick maths"
            WEBSHOP_PRICING -> if (hu) "Mennyi marad egy eladáson?" else "What's left per sale?"
            RESTAURANT_FOOD_COST -> if (hu) "Adagköltség és alapanyag-arány" else "Portion cost & food cost %"
            MENU_PRICING -> if (hu) "Cél-arányból javasolt étlapár" else "Menu price from target food cost"
            DAILY_CLOSE -> if (hu) "Készpénz, kártya, SZÉP – napi forgalom" else "Cash, card, vouchers – daily takings"
            TIP_SPLIT -> if (hu) "Közös borravaló igazságosan" else "Pooled tips, fairly"
            INVENTORY -> if (hu) "Mennyiség × egységár, készletérték" else "Qty × unit cost, stock value"
            INVOICE -> if (hu) "Tételek, nettó, ÁFA, bruttó" else "Items, net, VAT, gross"
            MARGIN_MARKUP -> if (hu) "Árrés % vs. felár % egy pillantásra" else "Margin % vs markup % at a glance"
            BREAK_EVEN -> if (hu) "Hány vendég kell havonta?" else "How many customers a month?"
            AD_BUDGET -> if (hu) "Mennyit költhetsz egy rendelésre?" else "Max ad spend per order"
            TRIP_SPLIT -> if (hu) "Több devizás költség, fejenként" else "Multi-currency costs per person"
            SHOPPING_LIST -> if (hu) "Gyors lista, végösszeggel" else "Quick list with a total"
        }
    }

    fun suggestedVAT(currency: CurrencyCode, fallback: BigDecimal): BigDecimal {
        if (currency != CurrencyCode.HUF) return fallback
        return when (this) {
            RESTAURANT_FOOD_COST, MENU_PRICING, DAILY_CLOSE -> BigDecimal("5")
            else -> fallback
        }
    }

    fun makeSheet(currency: CurrencyCode, vatRate: BigDecimal, language: AppLanguage): CalcSheet {
        val hu = language == AppLanguage.HU
        val huf = currency == CurrencyCode.HUF
        fun v(hufVal: String, otherVal: String) = if (huf) hufVal else otherVal
        val money = LineFormat.Currency(currency)

        val lines = mutableListOf<TapeLine>()
        fun add(label: String, formula: String, format: LineFormat = money, highlight: Boolean = false): String {
            val line = TapeLine(label = label, formula = formula, format = format, isHighlightedResult = highlight)
            lines.add(line)
            return DecimalEngine.token(line.id)
        }

        when (this) {
            BLANK -> return CalcSheet(
                title = if (hu) "Új lap" else "New Sheet",
                baseCurrency = currency,
                vatRate = vatRate,
                lines = emptyList()
            )

            WEBSHOP_PRICING -> {
                val gross = add(if (hu) "Bruttó eladási ár" else "Gross selling price", v("19990", "49.90"))
                val net = add(if (hu) "Nettó árbevétel" else "Net revenue", "$gross / (1 + vat%)")
                add(if (hu) "ÁFA összege" else "VAT amount", "$gross - $net")
                val cost = add(if (hu) "Nettó beszerzés" else "Net product cost", v("6800", "16.50"))
                val pack = add(if (hu) "Csomagolás" else "Packaging", v("450", "1.20"))
                val ship = add(if (hu) "Rád eső szállítás" else "Seller shipping", v("1490", "3.90"))
                val pay = add(if (hu) "Fizetési díj (1,9%)" else "Payment fee (1.9%)", "$gross * 1.9%")
                val margin = add(
                    if (hu) "Eladásonkénti fedezet" else "Contribution margin",
                    "$net - $cost - $pack - $ship - $pay",
                    highlight = true
                )
                add(
                    if (hu) "Fedezeti arány" else "Margin ratio",
                    "($margin / $net) * 100",
                    format = LineFormat.Percent,
                    highlight = true
                )
                return CalcSheet(
                    title = if (hu) "Webshop árazás" else "Webshop Pricing",
                    baseCurrency = currency,
                    vatRate = vatRate,
                    lines = lines
                )
            }

            RESTAURANT_FOOD_COST -> {
                val recipe = add(if (hu) "Recept alapanyagköltség" else "Recipe ingredient cost", v("6400", "18.40"))
                val portions = add(if (hu) "Adagszám" else "Portions", "4", LineFormat.Number)
                val perPortion = add(if (hu) "Alapanyag / adag" else "Cost per portion", "$recipe / $portions")
                val menuGross = add(if (hu) "Bruttó étlapár" else "Gross menu price", v("4990", "14.90"))
                val menuNet = add(if (hu) "Nettó étlapár" else "Net menu price", "$menuGross / (1 + vat%)")
                add(
                    if (hu) "Alapanyagköltség aránya" else "Food cost ratio",
                    "($perPortion / $menuNet) * 100",
                    LineFormat.Percent,
                    highlight = true
                )
                add(
                    if (hu) "Alapanyag után marad" else "After food cost",
                    "$menuNet - $perPortion",
                    money,
                    highlight = true
                )
                return CalcSheet(
                    title = if (hu) "Éttermi önköltség" else "Restaurant Food Cost",
                    baseCurrency = currency,
                    vatRate = vatRate,
                    lines = lines
                )
            }

            MENU_PRICING -> {
                val portion = add(if (hu) "Alapanyag / adag" else "Ingredients per portion", v("1350", "4.20"))
                val target = add(if (hu) "Cél alapanyag-arány" else "Target food cost", "30", LineFormat.Percent)
                val net = add(if (hu) "Javasolt nettó ár" else "Suggested net price", "$portion / ($target / 100)")
                add(if (hu) "Javasolt bruttó étlapár" else "Suggested gross menu price", "$net * (1 + vat%)", highlight = true)
                val actual = add(if (hu) "Jelenlegi bruttó étlapár" else "Current gross menu price", v("4490", "13.90"))
                add(
                    if (hu) "Jelenlegi alapanyag-arány" else "Current food cost",
                    "$portion / ($actual / (1 + vat%)) * 100",
                    LineFormat.Percent,
                    highlight = true
                )
            }

            DAILY_CLOSE -> {
                val drawer = add(if (hu) "Készpénz a kasszában" else "Cash in drawer", v("186400", "520"))
                val floatAmt = add(if (hu) "Nyitó váltópénz" else "Opening float", v("30000", "100"))
                val cash = add(if (hu) "Készpénzes forgalom" else "Cash takings", "$drawer - $floatAmt")
                val card = add(if (hu) "Bankkártya" else "Card", v("412900", "1180"))
                val voucher = add(if (hu) "SZÉP-kártya" else "Meal vouchers", v("58000", "160"))
                val gross = add(if (hu) "Napi bruttó forgalom" else "Gross daily takings", "$cash + $card + $voucher", highlight = true)
                add(if (hu) "Napi nettó forgalom" else "Net daily takings", "$gross / (1 + vat%)", highlight = true)
                add(if (hu) "Kártyás arány" else "Card share", "($card + $voucher) / $gross * 100", LineFormat.Percent)
            }

            TIP_SPLIT -> {
                val total = add(if (hu) "Összes borravaló" else "Total tips", v("48000", "160"))
                val people = add(if (hu) "Létszám" else "Staff", "6", LineFormat.Number)
                add(if (hu) "Fejenként" else "Per person", "$total / $people", highlight = true)
            }

            INVENTORY -> {
                add(if (hu) "Liszt (kg)" else "Flour (kg)", v("25 * 320", "25 * 0.85"))
                add(if (hu) "Tej (l)" else "Milk (l)", v("18 * 390", "18 * 1.05"))
                add(if (hu) "Olívaolaj (l)" else "Olive oil (l)", v("6 * 3890", "6 * 10.40"))
                add(if (hu) "Mozzarella (kg)" else "Mozzarella (kg)", v("8 * 2950", "8 * 7.90"))
                add(if (hu) "Készletérték (nettó)" else "Stock value (net)", "sum", highlight = true)
            }

            INVOICE -> {
                add(if (hu) "Tétel 1 – 3 óra tanácsadás" else "Item 1 – 3 h consulting", v("3 * 18000", "3 * 60"))
                add(if (hu) "Tétel 2 – anyag" else "Item 2 – materials", v("42500", "140"))
                val net = add(if (hu) "Nettó összesen" else "Net total", "sum")
                val vat = add(if (hu) "ÁFA" else "VAT", "$net * vat%")
                add(if (hu) "Bruttó végösszeg" else "Gross total", "$net + $vat", highlight = true)
            }

            MARGIN_MARKUP -> {
                val cost = add(if (hu) "Beszerzési ár (nettó)" else "Purchase cost (net)", v("4200", "12"))
                val gross = add(if (hu) "Eladási ár (bruttó)" else "Selling price (gross)", v("7990", "24.90"))
                val net = add(if (hu) "Eladási ár (nettó)" else "Selling price (net)", "$gross / (1 + vat%)")
                val marginAmt = add(if (hu) "Árrés (összeg)" else "Gross margin", "$net - $cost")
                add(if (hu) "Árrés % (eladási árból)" else "Margin % (of price)", "$marginAmt / $net * 100", LineFormat.Percent, highlight = true)
                add(if (hu) "Felár % (beszerzésre)" else "Markup % (on cost)", "$marginAmt / $cost * 100", LineFormat.Percent, highlight = true)
            }

            BREAK_EVEN -> {
                val fixed = add(if (hu) "Havi fix költség" else "Monthly fixed costs", v("2400000", "6800"))
                val ticket = add(if (hu) "Átlagos bruttó blokk" else "Average gross ticket", v("6500", "19"))
                val variable = add(if (hu) "Változó költség / blokk (nettó)" else "Variable cost per ticket (net)", v("1900", "5.50"))
                val contribution = add(if (hu) "Fedezet / blokk" else "Contribution per ticket", "$ticket / (1 + vat%) - $variable")
                val perMonth = add(if (hu) "Szükséges vendég / hó" else "Customers needed / month", "$fixed / $contribution", LineFormat.Number, highlight = true)
                val days = add(if (hu) "Nyitvatartási nap / hó" else "Open days / month", "26", LineFormat.Number)
                add(if (hu) "Szükséges vendég / nap" else "Customers needed / day", "$perMonth / $days", LineFormat.Number, highlight = true)
            }

            AD_BUDGET -> {
                val basket = add(if (hu) "Átlagos bruttó kosárérték" else "Average gross order", v("18900", "54"))
                val margin = add(if (hu) "Fedezet / rendelés" else "Contribution per order", v("5200", "15"))
                add(if (hu) "Max. hirdetési költség / rendelés" else "Max ad cost per order", margin, highlight = true)
                add(if (hu) "Megtérülési ROAS" else "Break-even ROAS", "$basket / $margin", LineFormat.Number, highlight = true)
            }

            TRIP_SPLIT -> {
                add(if (hu) "Szállás (3 éj)" else "Hotel (3 nights)", "185 * 3", LineFormat.Currency(CurrencyCode.EUR))
                add(if (hu) "Repülőjegy" else "Flights", v("48500 * 4", "120 * 4"))
                add(if (hu) "Bérautó" else "Car rental", "210", LineFormat.Currency(CurrencyCode.EUR))
                val total = add(if (hu) "Összesen" else "Total", "sum", highlight = true)
                val people = add(if (hu) "Létszám" else "People", "4", LineFormat.Number)
                add(if (hu) "Fejenként" else "Per person", "$total / $people", highlight = true)
            }

            SHOPPING_LIST -> {
                add(if (hu) "Paradicsom" else "Tomatoes", v("4 * 890", "4 * 2.40"))
                add(if (hu) "Kenyér" else "Bread", v("2 * 990", "2 * 2.80"))
                add(if (hu) "Kávé" else "Coffee", v("3490", "9.90"))
                add(if (hu) "Összesen" else "Total", "sum", highlight = true)
            }
        }

        return CalcSheet(
            title = title(language),
            baseCurrency = currency,
            vatRate = vatRate,
            lines = lines
        )
    }

    companion object {
        fun templatesIn(category: TemplateCategory): List<SheetTemplate> =
            entries.filter { it.category == category }
    }
}

object QuickEntry {
    private val exprChars = "0123456789.,+-*/xX×÷()% ".toSet()
    private val multRegex = Regex("""(?<=[0-9)])\s*[xX×]\s*(?=[0-9(])""")

    fun parse(raw: String): Pair<String, String>? {
        val text = raw.trim()
        if (text.isEmpty()) return null

        var splitIdx: Int? = null
        for (i in text.indices) {
            if (i == 0 || text[i - 1] == ' ') {
                val rest = text.substring(i)
                val first = rest.firstOrNull()
                if (first != null &&
                    (first.isDigit() || first == '(' || first == '-' || first == '+') &&
                    rest.all { exprChars.contains(it) } &&
                    rest.any { it.isDigit() }
                ) {
                    splitIdx = i
                    break
                }
            }
        }
        val idx = splitIdx ?: return null
        val label = text.substring(0, idx).trim()
        var formula = text.substring(idx).trim()
        formula = multRegex.replace(formula, " * ").replace("÷", "/")
        return label to formula
    }
}

object SheetExport {
    fun csv(sheet: CalcSheet, evaluated: List<EvaluatedLine>, language: AppLanguage): String {
        val hu = language == AppLanguage.HU
        val sep = if (hu) ";" else ","
        fun cell(s: String): String {
            val needs = s.contains(sep) || s.contains("\"") || s.contains("\n")
            return if (needs) "\"${s.replace("\"", "\"\"")}\"" else s
        }
        fun num(d: BigDecimal?): String {
            if (d == null) return ""
            val s = d.stripTrailingZeros().toPlainString()
            return if (hu) s.replace(".", ",") else s
        }
        val header = listOf(
            "#",
            if (hu) "Megnevezés" else "Label",
            if (hu) "Képlet" else "Formula",
            if (hu) "Érték" else "Value",
            if (hu) "Egység" else "Unit"
        ).joinToString(sep)

        val rows = mutableListOf(header)
        evaluated.forEachIndexed { idx, ev ->
            val unit = when (val fmt = ev.line.format) {
                is LineFormat.Currency -> fmt.code.name
                LineFormat.Percent -> "%"
                LineFormat.Number -> ""
            }
            rows.add(
                listOf(
                    (idx + 1).toString(),
                    cell(ev.line.label),
                    cell(DecimalEngine.displayFormula(ev.line.formula, sheet.lines)),
                    num(ev.roundedValue),
                    unit
                ).joinToString(sep)
            )
        }
        return "\uFEFF" + rows.joinToString("\r\n") + "\r\n"
    }

    fun text(sheet: CalcSheet, evaluated: List<EvaluatedLine>, language: AppLanguage): String {
        val out = mutableListOf(
            sheet.title,
            "─".repeat(sheet.title.length.coerceIn(8, 32))
        )
        for (ev in evaluated) {
            val label = ev.line.label.ifBlank { DecimalEngine.displayFormula(ev.line.formula, sheet.lines) }
            val value = Formatting.formatLineValue(ev, language)
            out.add(if (ev.line.isHighlightedResult) "▶ $label: $value" else "  $label: $value")
        }
        out.add("")
        out.add("KALK")
        return out.joinToString("\n")
    }
}
