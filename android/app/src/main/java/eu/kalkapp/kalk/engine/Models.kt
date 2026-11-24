package eu.kalkapp.kalk.engine

import org.json.JSONArray
import org.json.JSONObject
import java.math.BigDecimal
import java.math.RoundingMode
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale
import java.util.UUID

enum class AppLanguage(val code: String, val displayName: String) {
    HU("hu", "Magyar"),
    EN("en", "English");

    companion object {
        fun fromCode(code: String): AppLanguage = entries.firstOrNull { it.code == code } ?: HU
    }
}

enum class AppMode {
    SIMPLE, CALCULATOR, FX, SHEETS
}

enum class CurrencyCode(
    val symbol: String,
    val isSuffix: Boolean,
    val defaultScale: Int,
    val nameHU: String,
    val nameEN: String
) {
    EUR("€", false, 2, "Euró", "Euro"),
    HUF("Ft", true, 0, "Magyar forint", "Hungarian forint"),
    USD("$", false, 2, "Amerikai dollár", "US dollar"),
    GBP("£", false, 2, "Angol font", "British pound"),
    CHF("CHF", true, 2, "Svájci frank", "Swiss franc"),
    PLN("zł", true, 2, "Lengyel złoty", "Polish złoty"),
    CZK("Kč", true, 2, "Cseh korona", "Czech koruna"),
    RON("lei", true, 2, "Román lej", "Romanian leu"),
    SEK("kr", true, 2, "Svéd korona", "Swedish krona"),
    DKK("kr", true, 2, "Dán korona", "Danish krone");

    fun displayName(lang: AppLanguage): String = if (lang == AppLanguage.HU) nameHU else nameEN

    companion object {
        fun fromRaw(raw: String): CurrencyCode = entries.firstOrNull { it.name.equals(raw, ignoreCase = true) } ?: HUF
    }
}

data class VATCountryPreset(
    val id: String,
    val countryNameHU: String,
    val countryNameEN: String,
    val rates: List<BigDecimal>
) {
    companion object {
        val europePresets = listOf(
            VATCountryPreset("HU", "Magyarország", "Hungary", listOf(BigDecimal("27"), BigDecimal("18"), BigDecimal("5"))),
            VATCountryPreset("DE", "Németország", "Germany", listOf(BigDecimal("19"), BigDecimal("7"))),
            VATCountryPreset("AT", "Ausztria", "Austria", listOf(BigDecimal("20"), BigDecimal("13"), BigDecimal("10"))),
            VATCountryPreset("FR", "Franciaország", "France", listOf(BigDecimal("20"), BigDecimal("10"), BigDecimal("5.5"))),
            VATCountryPreset("ES", "Spanyolország", "Spain", listOf(BigDecimal("21"), BigDecimal("10"), BigDecimal("4"))),
            VATCountryPreset("NL", "Hollandia", "Netherlands", listOf(BigDecimal("21"), BigDecimal("9"))),
            VATCountryPreset("CZ", "Csehország", "Czechia", listOf(BigDecimal("21"), BigDecimal("12"))),
            VATCountryPreset("PL", "Lengyelország", "Poland", listOf(BigDecimal("23"), BigDecimal("8"), BigDecimal("5"))),
            VATCountryPreset("SK", "Szlovákia", "Slovakia", listOf(BigDecimal("23"), BigDecimal("19"), BigDecimal("5"))),
            VATCountryPreset("RO", "Románia", "Romania", listOf(BigDecimal("19"), BigDecimal("9"), BigDecimal("5")))
        )
    }
}

sealed class LineFormat {
    data class Currency(val code: CurrencyCode) : LineFormat()
    data object Percent : LineFormat()
    data object Number : LineFormat()

    val currencyCode: CurrencyCode?
        get() = (this as? Currency)?.code

    fun toJson(): JSONObject = JSONObject().apply {
        when (this@LineFormat) {
            is Currency -> {
                put("type", "currency")
                put("code", code.name)
            }
            Percent -> put("type", "percent")
            Number -> put("type", "number")
        }
    }

    companion object {
        fun fromJson(obj: JSONObject?): LineFormat {
            if (obj == null) return Currency(CurrencyCode.HUF)
            return when (obj.optString("type")) {
                "percent" -> Percent
                "number" -> Number
                else -> Currency(CurrencyCode.fromRaw(obj.optString("code", "HUF")))
            }
        }
    }
}

enum class FXRateSource(val raw: String) {
    ECB_REFERENCE("ecbReference"),
    MANUAL("manual"),
    REVOLUT_LIVE("revolutLive");

    val shortBadge: String
        get() = when (this) {
            ECB_REFERENCE -> "EKB"
            REVOLUT_LIVE -> "REV"
            MANUAL -> "FX"
        }

    companion object {
        fun fromRaw(s: String): FXRateSource = entries.firstOrNull { it.raw == s } ?: ECB_REFERENCE
    }
}

data class FrozenFXStamp(
    val sourceCurrency: CurrencyCode,
    val targetCurrency: CurrencyCode,
    val sourceAmount: BigDecimal,
    val appliedRate: BigDecimal,
    val rateDate: String,
    val source: FXRateSource,
    val feeSummary: String? = null
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("sourceCurrency", sourceCurrency.name)
        put("targetCurrency", targetCurrency.name)
        put("sourceAmount", sourceAmount.toPlainString())
        put("appliedRate", appliedRate.toPlainString())
        put("rateDate", rateDate)
        put("source", source.raw)
        if (feeSummary != null) put("feeSummary", feeSummary)
    }

    companion object {
        fun fromJson(obj: JSONObject?): FrozenFXStamp? {
            if (obj == null) return null
            return FrozenFXStamp(
                sourceCurrency = CurrencyCode.fromRaw(obj.optString("sourceCurrency", "EUR")),
                targetCurrency = CurrencyCode.fromRaw(obj.optString("targetCurrency", "HUF")),
                sourceAmount = obj.optString("sourceAmount", "0").toBigDecimalOrNull() ?: BigDecimal.ZERO,
                appliedRate = obj.optString("appliedRate", "1").toBigDecimalOrNull() ?: BigDecimal.ONE,
                rateDate = obj.optString("rateDate", ""),
                source = FXRateSource.fromRaw(obj.optString("source", "ecbReference")),
                feeSummary = if (obj.has("feeSummary") && !obj.isNull("feeSummary")) obj.optString("feeSummary") else null
            )
        }
    }
}

data class TapeLine(
    val id: String = UUID.randomUUID().toString(),
    val label: String = "",
    val formula: String = "",
    val format: LineFormat = LineFormat.Currency(CurrencyCode.HUF),
    val fxStamp: FrozenFXStamp? = null,
    val isHighlightedResult: Boolean = false
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("label", label)
        put("formula", formula)
        put("format", format.toJson())
        if (fxStamp != null) put("fxStamp", fxStamp.toJson())
        put("isHighlightedResult", isHighlightedResult)
    }

    companion object {
        fun fromJson(obj: JSONObject): TapeLine = TapeLine(
            id = obj.optString("id", UUID.randomUUID().toString()),
            label = obj.optString("label", ""),
            formula = obj.optString("formula", ""),
            format = LineFormat.fromJson(obj.optJSONObject("format")),
            fxStamp = FrozenFXStamp.fromJson(obj.optJSONObject("fxStamp")),
            isHighlightedResult = obj.optBoolean("isHighlightedResult", false)
        )
    }
}

data class CalcSheet(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val baseCurrency: CurrencyCode = CurrencyCode.HUF,
    val vatRate: BigDecimal = BigDecimal("27"),
    val lines: List<TapeLine> = emptyList(),
    val isPinned: Boolean = false,
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("title", title)
        put("baseCurrency", baseCurrency.name)
        put("vatRate", vatRate.toPlainString())
        put("isPinned", isPinned)
        put("createdAt", createdAt)
        put("updatedAt", updatedAt)
        val arr = JSONArray()
        lines.forEach { arr.put(it.toJson()) }
        put("lines", arr)
    }

    companion object {
        fun fromJson(obj: JSONObject): CalcSheet {
            val arr = obj.optJSONArray("lines") ?: JSONArray()
            val parsedLines = buildList {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { add(TapeLine.fromJson(it)) }
                }
            }
            return CalcSheet(
                id = obj.optString("id", UUID.randomUUID().toString()),
                title = obj.optString("title", "Új lap"),
                baseCurrency = CurrencyCode.fromRaw(obj.optString("baseCurrency", "HUF")),
                vatRate = obj.optString("vatRate", "27").toBigDecimalOrNull() ?: BigDecimal("27"),
                lines = parsedLines,
                isPinned = obj.optBoolean("isPinned", false),
                createdAt = obj.optLong("createdAt", System.currentTimeMillis()),
                updatedAt = obj.optLong("updatedAt", System.currentTimeMillis())
            )
        }
    }
}

data class EvaluatedLine(
    val line: TapeLine,
    val rawValue: BigDecimal?,
    val roundedValue: BigDecimal?,
    val error: String? = null
)

data class SimpleLogItem(
    val id: String = UUID.randomUUID().toString(),
    val expression: String,
    val result: String,
    val rawFormula: String,
    val createdAt: Long = System.currentTimeMillis()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("expression", expression)
        put("result", result)
        put("rawFormula", rawFormula)
        put("createdAt", createdAt)
    }

    companion object {
        fun fromJson(obj: JSONObject): SimpleLogItem = SimpleLogItem(
            id = obj.optString("id", UUID.randomUUID().toString()),
            expression = obj.optString("expression", ""),
            result = obj.optString("result", "0"),
            rawFormula = obj.optString("rawFormula", "0"),
            createdAt = obj.optLong("createdAt", System.currentTimeMillis())
        )
    }
}

data class ExchangeRateTable(
    val perEUR: Map<CurrencyCode, BigDecimal>,
    val publicationDate: String
) {
    fun rate(from: CurrencyCode, to: CurrencyCode): BigDecimal {
        if (from == to) return BigDecimal.ONE
        val fromPerEur = perEUR[from] ?: return BigDecimal.ONE
        val toPerEur = perEUR[to] ?: return BigDecimal.ONE
        if (fromPerEur.compareTo(BigDecimal.ZERO) == 0) return BigDecimal.ONE
        return toPerEur.divide(fromPerEur, 10, RoundingMode.HALF_UP)
    }

    fun convert(amount: BigDecimal, from: CurrencyCode, to: CurrencyCode): BigDecimal {
        if (from == to) return amount
        return amount.multiply(rate(from, to))
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("publicationDate", publicationDate)
        val ratesObj = JSONObject()
        perEUR.forEach { (k, v) -> ratesObj.put(k.name, v.toPlainString()) }
        put("perEUR", ratesObj)
    }

    companion object {
        val defaultFallback = ExchangeRateTable(
            perEUR = mapOf(
                CurrencyCode.EUR to BigDecimal("1"),
                CurrencyCode.HUF to BigDecimal("373.55"),
                CurrencyCode.USD to BigDecimal("1.099"),
                CurrencyCode.GBP to BigDecimal("0.83735"),
                CurrencyCode.CHF to BigDecimal("0.9223"),
                CurrencyCode.PLN to BigDecimal("4.4583"),
                CurrencyCode.CZK to BigDecimal("24.469"),
                CurrencyCode.RON to BigDecimal("5.3493"),
                CurrencyCode.SEK to BigDecimal("11.2125"),
                CurrencyCode.DKK to BigDecimal("7.4746")
            ),
            publicationDate = "2026-11-20"
        )

        fun fromJson(obj: JSONObject?): ExchangeRateTable? {
            if (obj == null) return null
            val ratesObj = obj.optJSONObject("perEUR") ?: return null
            val map = mutableMapOf<CurrencyCode, BigDecimal>()
            CurrencyCode.entries.forEach { code ->
                val raw = ratesObj.optString(code.name, "")
                val bd = raw.toBigDecimalOrNull() ?: defaultFallback.perEUR[code] ?: BigDecimal.ONE
                map[code] = bd
            }
            return ExchangeRateTable(
                perEUR = map,
                publicationDate = obj.optString("publicationDate", defaultFallback.publicationDate)
            )
        }
    }
}

object Formatting {
    fun formatDecimal(
        value: BigDecimal,
        maxFractionDigits: Int = 2,
        minFractionDigits: Int = 0,
        language: AppLanguage = AppLanguage.HU
    ): String {
        val symbols = DecimalFormatSymbols(Locale.US).apply {
            groupingSeparator = ' '
            decimalSeparator = if (language == AppLanguage.HU) ',' else '.'
        }
        val pattern = buildString {
            append("#,##0")
            if (maxFractionDigits > 0) {
                append(".")
                repeat(minFractionDigits) { append("0") }
                repeat((maxFractionDigits - minFractionDigits).coerceAtLeast(0)) { append("#") }
            }
        }
        val df = DecimalFormat(pattern, symbols).apply {
            roundingMode = RoundingMode.HALF_UP
        }
        val cleaned = if (value.compareTo(BigDecimal.ZERO) == 0) BigDecimal.ZERO else value
        return df.format(cleaned)
    }

    fun formatCurrency(
        value: BigDecimal,
        currency: CurrencyCode,
        language: AppLanguage = AppLanguage.HU
    ): String {
        val scale = currency.defaultScale
        val num = formatDecimal(value, maxFractionDigits = scale, minFractionDigits = scale, language = language)
        return if (currency.isSuffix) "$num ${currency.symbol}" else "${currency.symbol}$num"
    }

    fun formatLineValue(ev: EvaluatedLine, language: AppLanguage): String {
        val v = ev.roundedValue ?: ev.rawValue ?: return "—"
        return when (val fmt = ev.line.format) {
            is LineFormat.Currency -> formatCurrency(v, fmt.code, language)
            LineFormat.Percent -> "${formatDecimal(v, maxFractionDigits = 1, minFractionDigits = 0, language = language)}%"
            LineFormat.Number -> formatDecimal(v, maxFractionDigits = 2, minFractionDigits = 0, language = language)
        }
    }

    fun formatInputPlain(value: BigDecimal, maxScale: Int = 6): String {
        val scaled = value.setScale(maxScale, RoundingMode.HALF_UP).stripTrailingZeros()
        return if (scaled.compareTo(BigDecimal.ZERO) == 0) "0" else scaled.toPlainString()
    }

    fun parseUserDecimal(raw: String): BigDecimal? {
        val cleaned = raw
            .replace("\u202F", "")
            .replace("\u00A0", "")
            .replace(" ", "")
            .replace(",", ".")
            .trim()
        return cleaned.toBigDecimalOrNull()
    }
}
