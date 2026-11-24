package eu.kalkapp.kalk.engine

import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.math.BigDecimal
import java.math.RoundingMode
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

enum class FXProvider(val raw: String) {
    REVOLUT("revolut"),
    ECB("ecb"),
    BANK("bank"),
    MANUAL("manual");

    companion object {
        fun fromRaw(raw: String): FXProvider = entries.firstOrNull { it.raw == raw } ?: REVOLUT
    }
}

enum class RevolutPlan(
    val raw: String,
    val displayName: String,
    val monthlyLimitHUF: BigDecimal?,
    val overLimitPercent: BigDecimal,
    val weekendPercent: BigDecimal
) {
    STANDARD("standard", "Standard", BigDecimal("350000"), BigDecimal("1"), BigDecimal("1")),
    PLUS("plus", "Plus", BigDecimal("1050000"), BigDecimal("0.5"), BigDecimal("0.5")),
    PREMIUM("premium", "Premium+", null, BigDecimal.ZERO, BigDecimal.ZERO);

    companion object {
        fun fromRaw(raw: String): RevolutPlan = entries.firstOrNull { it.raw == raw } ?: STANDARD

        fun isWeekendWindow(nowMillis: Long = System.currentTimeMillis()): Boolean {
            val cal = Calendar.getInstance(TimeZone.getTimeZone("America/New_York"))
            cal.timeInMillis = nowMillis
            val wd = cal.get(Calendar.DAY_OF_WEEK)
            val hour = cal.get(Calendar.HOUR_OF_DAY)
            return when (wd) {
                Calendar.FRIDAY -> hour >= 17
                Calendar.SATURDAY -> true
                Calendar.SUNDAY -> hour < 18
                else -> false
            }
        }
    }
}

data class RevolutFeeBreakdown(
    val weekendFee: BigDecimal,
    val overLimitFee: BigDecimal,
    val isWeekend: Boolean,
    val excessHUF: BigDecimal
) {
    val total: BigDecimal get() = weekendFee.add(overLimitFee)
}

object RevolutEstimator {
    fun fees(
        plan: RevolutPlan,
        amount: BigDecimal,
        amountInHUF: BigDecimal,
        usedThisMonthHUF: BigDecimal,
        nowMillis: Long = System.currentTimeMillis()
    ): RevolutFeeBreakdown {
        val weekend = RevolutPlan.isWeekendWindow(nowMillis)
        val weekendFee = if (weekend) {
            amount.multiply(plan.weekendPercent).divide(BigDecimal(100), 6, RoundingMode.HALF_UP)
        } else BigDecimal.ZERO

        var excessHUF = BigDecimal.ZERO
        val limit = plan.monthlyLimitHUF
        if (limit != null && amountInHUF > BigDecimal.ZERO) {
            val remaining = (limit.subtract(usedThisMonthHUF.max(BigDecimal.ZERO))).max(BigDecimal.ZERO)
            excessHUF = (amountInHUF.subtract(remaining)).max(BigDecimal.ZERO)
        }
        val excessShare = if (amountInHUF > BigDecimal.ZERO) {
            excessHUF.divide(amountInHUF, 8, RoundingMode.HALF_UP)
        } else BigDecimal.ZERO
        val overLimitFee = amount
            .multiply(excessShare)
            .multiply(plan.overLimitPercent)
            .divide(BigDecimal(100), 6, RoundingMode.HALF_UP)

        return RevolutFeeBreakdown(
            weekendFee = DecimalEngine.round(weekendFee, 4),
            overLimitFee = DecimalEngine.round(overLimitFee, 4),
            isWeekend = weekend,
            excessHUF = DecimalEngine.round(excessHUF, 0)
        )
    }
}

data class RevolutLiveQuote(
    val from: CurrencyCode,
    val to: CurrencyCode,
    val rate: BigDecimal,
    val fetchedAtMillis: Long,
    val planFees: Map<String, BigDecimal>
)

sealed class FXFeeMode {
    data object None : FXFeeMode()
    data class Percent(val pct: BigDecimal) : FXFeeMode()
    data class Fixed(val amountInSource: BigDecimal) : FXFeeMode()
}

data class FXQuote(
    val sourceAmount: BigDecimal,
    val sourceCurrency: CurrencyCode,
    val targetCurrency: CurrencyCode,
    val appliedRate: BigDecimal,
    val effectiveRate: BigDecimal,
    val feeInSource: BigDecimal,
    val netTargetAmount: BigDecimal,
    val rateDate: String,
    val source: FXRateSource,
    val feeSummary: String?
)

object FXEngine {
    fun calculate(
        amount: BigDecimal,
        from: CurrencyCode,
        to: CurrencyCode,
        rateTable: ExchangeRateTable,
        manualRate: BigDecimal? = null,
        feeMode: FXFeeMode = FXFeeMode.None,
        sourceOverride: FXRateSource? = null,
        rateDateOverride: String? = null,
        language: AppLanguage = AppLanguage.HU
    ): FXQuote {
        val safeAmount = amount.max(BigDecimal.ZERO)
        val isManual = manualRate != null && manualRate > BigDecimal.ZERO
        val appliedRate = if (isManual) manualRate!! else rateTable.rate(from, to)
        val rateSource = sourceOverride ?: if (isManual) FXRateSource.MANUAL else FXRateSource.ECB_REFERENCE

        val (feeInSource, feeSummary) = when (feeMode) {
            FXFeeMode.None -> BigDecimal.ZERO to null
            is FXFeeMode.Percent -> if (feeMode.pct > BigDecimal.ZERO) {
                safeAmount.multiply(feeMode.pct).divide(BigDecimal(100), 6, RoundingMode.HALF_UP) to
                    "${Formatting.formatDecimal(feeMode.pct, 2, 0, language)}%"
            } else BigDecimal.ZERO to null
            is FXFeeMode.Fixed -> if (feeMode.amountInSource > BigDecimal.ZERO) {
                val f = safeAmount.min(feeMode.amountInSource)
                f to Formatting.formatCurrency(feeMode.amountInSource, from, language)
            } else BigDecimal.ZERO to null
        }

        val netSource = (safeAmount.subtract(feeInSource)).max(BigDecimal.ZERO)
        val netTargetRaw = if (from == to) safeAmount else netSource.multiply(appliedRate)
        val netTarget = DecimalEngine.round(netTargetRaw, to.defaultScale)
        val effectiveRate = if (safeAmount > BigDecimal.ZERO) {
            netTargetRaw.divide(safeAmount, 8, RoundingMode.HALF_UP)
        } else appliedRate

        return FXQuote(
            sourceAmount = safeAmount,
            sourceCurrency = from,
            targetCurrency = to,
            appliedRate = appliedRate,
            effectiveRate = effectiveRate,
            feeInSource = DecimalEngine.round(feeInSource, from.defaultScale),
            netTargetAmount = netTarget,
            rateDate = rateDateOverride ?: rateTable.publicationDate,
            source = rateSource,
            feeSummary = feeSummary
        )
    }

    fun makeFrozenTapeLine(quote: FXQuote, label: String? = null): TapeLine {
        val defaultLabel = "${quote.sourceCurrency.name}→${quote.targetCurrency.name} (${quote.rateDate})"
        val stamp = FrozenFXStamp(
            sourceCurrency = quote.sourceCurrency,
            targetCurrency = quote.targetCurrency,
            sourceAmount = quote.sourceAmount,
            appliedRate = quote.appliedRate,
            rateDate = quote.rateDate,
            source = quote.source,
            feeSummary = quote.feeSummary
        )
        return TapeLine(
            label = label ?: defaultLabel,
            formula = quote.netTargetAmount.stripTrailingZeros().toPlainString(),
            format = LineFormat.Currency(quote.targetCurrency),
            fxStamp = stamp
        )
    }
}

enum class FXTimeframe(val raw: String, val daysBack: Int) {
    WEEK("1W", 10),
    MONTH("1M", 30),
    QUARTER("3M", 90),
    YEAR("1Y", 365);

    fun label(language: AppLanguage): String = if (language == AppLanguage.HU) {
        when (this) {
            WEEK -> "1H"
            MONTH -> "1HÓ"
            QUARTER -> "3HÓ"
            YEAR -> "1ÉV"
        }
    } else raw
}

data class FXHistoryPoint(
    val dateString: String,
    val rate: BigDecimal
) {
    val doubleRate: Double get() = rate.toDouble()
}

data class FXChartSummary(
    val points: List<FXHistoryPoint>,
    val firstRate: BigDecimal,
    val latestRate: BigDecimal,
    val minRate: BigDecimal,
    val maxRate: BigDecimal,
    val avgRate: BigDecimal,
    val changeAbsolute: BigDecimal,
    val changePercent: BigDecimal,
    val isPositive: Boolean,
    val isPlaceholder: Boolean = false
) {
    val rangePosition: Float
        get() {
            val minD = minRate.toDouble()
            val maxD = maxRate.toDouble()
            val curD = latestRate.toDouble()
            if (maxD <= minD) return 0.5f
            return ((curD - minD) / (maxD - minD)).toFloat().coerceIn(0f, 1f)
        }

    companion object {
        fun build(points: List<FXHistoryPoint>, placeholder: Boolean = false): FXChartSummary? {
            if (points.isEmpty()) return null
            val first = points.first().rate
            val last = points.last().rate
            var minR = first
            var maxR = first
            var sum = BigDecimal.ZERO
            for (pt in points) {
                if (pt.rate < minR) minR = pt.rate
                if (pt.rate > maxR) maxR = pt.rate
                sum = sum.add(pt.rate)
            }
            val avg = sum.divide(BigDecimal(points.size), 6, RoundingMode.HALF_UP)
            val diff = last.subtract(first)
            val pct = if (first > BigDecimal.ZERO) {
                diff.divide(first, 6, RoundingMode.HALF_UP).multiply(BigDecimal(100))
            } else BigDecimal.ZERO
            return FXChartSummary(
                points = points,
                firstRate = first,
                latestRate = last,
                minRate = minR,
                maxRate = maxR,
                avgRate = avg,
                changeAbsolute = diff,
                changePercent = DecimalEngine.round(pct, 2),
                isPositive = diff >= BigDecimal.ZERO,
                isPlaceholder = placeholder
            )
        }

        fun fallback(from: CurrencyCode, to: CurrencyCode, rateTable: ExchangeRateTable): FXChartSummary {
            val cur = rateTable.rate(from, to)
            val pts = listOf(
                FXHistoryPoint(rateTable.publicationDate, cur),
                FXHistoryPoint(rateTable.publicationDate, cur)
            )
            return build(pts, placeholder = true)!!
        }
    }
}

object FXNetworkClient {
    private fun httpGet(urlStr: String, headers: Map<String, String> = emptyMap(), timeoutMs: Int = 10_000): String {
        val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = timeoutMs
            readTimeout = timeoutMs
            headers.forEach { (k, v) -> setRequestProperty(k, v) }
        }
        try {
            val code = conn.responseCode
            if (code !in 200..299) throw RuntimeException("HTTP $code")
            return BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    suspend fun fetchLatestECB(): ExchangeRateTable = withContext(Dispatchers.IO) {
        val targets = CurrencyCode.entries.filter { it != CurrencyCode.EUR }.joinToString(",") { it.name }
        val jsonStr = httpGet("https://api.frankfurter.dev/v1/latest?from=EUR&to=$targets")
        val obj = JSONObject(jsonStr)
        val date = obj.optString("date", ExchangeRateTable.defaultFallback.publicationDate)
        val ratesObj = obj.getJSONObject("rates")
        val map = mutableMapOf(CurrencyCode.EUR to BigDecimal.ONE)
        for (code in CurrencyCode.entries) {
            if (code == CurrencyCode.EUR) continue
            if (ratesObj.has(code.name)) {
                map[code] = BigDecimal.valueOf(ratesObj.getDouble(code.name))
            } else {
                ExchangeRateTable.defaultFallback.perEUR[code]?.let { map[code] = it }
            }
        }
        ExchangeRateTable(map, date)
    }

    suspend fun fetchECBHistory(
        from: CurrencyCode,
        to: CurrencyCode,
        timeframe: FXTimeframe,
        fallbackTable: ExchangeRateTable
    ): FXChartSummary = withContext(Dispatchers.IO) {
        if (from == to) return@withContext FXChartSummary.fallback(from, to, fallbackTable)
        val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val endCal = Calendar.getInstance()
        val startCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -timeframe.daysBack) }
        val startStr = sdf.format(startCal.time)
        val endStr = sdf.format(endCal.time)
        val url = "https://api.frankfurter.dev/v1/$startStr..$endStr?from=${from.name}&to=${to.name}"
        val jsonStr = httpGet(url)
        val obj = JSONObject(jsonStr)
        val ratesObj = obj.getJSONObject("rates")
        val keys = mutableListOf<String>()
        val iter = ratesObj.keys()
        while (iter.hasNext()) keys.add(iter.next())
        keys.sort()
        val pts = keys.mapNotNull { day ->
            val dayObj = ratesObj.optJSONObject(day) ?: return@mapNotNull null
            if (!dayObj.has(to.name)) return@mapNotNull null
            FXHistoryPoint(day, BigDecimal.valueOf(dayObj.getDouble(to.name)))
        }
        FXChartSummary.build(pts) ?: FXChartSummary.fallback(from, to, fallbackTable)
    }

    suspend fun fetchRevolutLive(
        from: CurrencyCode,
        to: CurrencyCode,
        amount: BigDecimal,
        language: AppLanguage
    ): RevolutLiveQuote = withContext(Dispatchers.IO) {
        val safe = amount.max(BigDecimal.ONE)
        val minor = DecimalEngine.round(safe.multiply(BigDecimal(100)), 0).toLong()
        val url = "https://www.revolut.com/api/exchange/quote?amount=$minor&country=HU&fromCurrency=${from.name}&isRecipientAmount=false&toCurrency=${to.name}"
        val jsonStr = httpGet(
            url,
            headers = mapOf(
                "Accept" to "application/json",
                "Accept-Language" to if (language == AppLanguage.HU) "hu-HU,hu;q=0.9" else "en-GB,en;q=0.9"
            )
        )
        val obj = JSONObject(jsonStr)
        val rateObj = obj.getJSONObject("rate")
        val r = rateObj.getDouble("rate")
        if (r <= 0.0) throw RuntimeException("Invalid Revolut rate")
        val ts = if (rateObj.has("timestamp") && !rateObj.isNull("timestamp")) {
            rateObj.getLong("timestamp")
        } else System.currentTimeMillis()
        val fees = mutableMapOf<String, BigDecimal>()
        val plansArr = obj.optJSONArray("plans")
        if (plansArr != null) {
            for (i in 0 until plansArr.length()) {
                val p = plansArr.optJSONObject(i) ?: continue
                val id = p.optString("id", "").uppercase()
                val totalObj = p.optJSONObject("fees")?.optJSONObject("total")
                if (totalObj != null && totalObj.has("amount")) {
                    fees[id] = BigDecimal.valueOf(totalObj.getDouble("amount"))
                        .divide(BigDecimal(100), 4, RoundingMode.HALF_UP)
                }
            }
        }
        RevolutLiveQuote(
            from = from,
            to = to,
            rate = BigDecimal.valueOf(r),
            fetchedAtMillis = ts,
            planFees = fees
        )
    }
}

enum class AIModel(val raw: String) {
    OPUS("claude-opus-5-5"),
    HAIKU("claude-haiku-5-5");

    fun title(lang: AppLanguage): String = when (this) {
        OPUS -> if (lang == AppLanguage.HU) "Opus 5.5 – pontosabb" else "Opus 5.5 – most accurate"
        HAIKU -> if (lang == AppLanguage.HU) "Haiku 5.5 – olcsóbb, gyorsabb" else "Haiku 5.5 – cheaper, faster"
    }

    companion object {
        fun fromRaw(s: String): AIModel = entries.firstOrNull { it.raw == s } ?: OPUS
    }
}

data class AIDraftLine(
    val id: String = UUID.randomUUID().toString(),
    val label: String,
    val formula: String,
    val kind: String, // "item", "total", "note"
    val included: Boolean = true
)

data class AIDraft(
    val title: String,
    val lines: List<AIDraftLine>
)

data class AIAdvice(
    val reply: String,
    val suggestedLines: List<AIDraftLine>
)

object ClaudeAI {
    private const val ENDPOINT = "https://api.anthropic.com/v1/messages"

    private fun draftSchemaJson(): JSONObject = JSONObject().apply {
        put("type", "object")
        put("additionalProperties", false)
        put("required", JSONArray().put("title").put("lines"))
        put("properties", JSONObject().apply {
            put("title", JSONObject().put("type", "string"))
            put("lines", lineItemsSchemaJson())
        })
    }

    private fun adviceSchemaJson(): JSONObject = JSONObject().apply {
        put("type", "object")
        put("additionalProperties", false)
        put("required", JSONArray().put("reply").put("suggestedLines"))
        put("properties", JSONObject().apply {
            put("reply", JSONObject().put("type", "string"))
            put("suggestedLines", lineItemsSchemaJson())
        })
    }

    private fun lineItemsSchemaJson(): JSONObject = JSONObject().apply {
        put("type", "array")
        put("items", JSONObject().apply {
            put("type", "object")
            put("additionalProperties", false)
            put("required", JSONArray().put("label").put("formula").put("kind"))
            put("properties", JSONObject().apply {
                put("label", JSONObject().put("type", "string"))
                put("formula", JSONObject().put("type", "string"))
                put("kind", JSONObject().apply {
                    put("type", "string")
                    put("enum", JSONArray().put("item").put("total").put("note"))
                })
            })
        })
    }

    private fun sanitize(line: AIDraftLine): AIDraftLine {
        val f = line.formula.trim()
        if (f.equals("sum", ignoreCase = true)) return line.copy(formula = "sum")
        val allowed = "0123456789.+-*/()%".toSet()
        val cleaned = f
            .replace("×", "*")
            .replace("÷", "/")
            .replace(",", ".")
            .filter { allowed.contains(it) }
        return if (cleaned.isEmpty()) {
            line.copy(formula = "0", kind = "note")
        } else {
            line.copy(formula = cleaned)
        }
    }

    fun tapeLines(draft: AIDraft, currency: CurrencyCode): List<TapeLine> =
        draft.lines.filter { it.included }.map { d ->
            TapeLine(
                label = d.label,
                formula = d.formula,
                format = LineFormat.Currency(currency),
                isHighlightedResult = d.kind == "total"
            )
        }

    private fun postAnthropic(apiKey: String, model: AIModel, body: JSONObject, timeoutMs: Int): JSONObject {
        val conn = (URL(ENDPOINT).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            doOutput = true
            connectTimeout = timeoutMs
            readTimeout = timeoutMs
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("x-api-key", apiKey)
            setRequestProperty("anthropic-version", "2026-10-21")
            if (model == AIModel.OPUS) {
                setRequestProperty("anthropic-beta", "server-side-fallback-2026-07-01")
            }
        }
        try {
            val payload = body.toString().toByteArray(Charsets.UTF_8)
            conn.outputStream.use { it.write(payload) }
            val status = conn.responseCode
            val stream = if (status in 200..299) conn.inputStream else conn.errorStream
            val respStr = stream?.let { BufferedReader(InputStreamReader(it, Charsets.UTF_8)).use { r -> r.readText() } } ?: ""
            if (status !in 200..299) {
                val errMsg = runCatching {
                    JSONObject(respStr).optJSONObject("error")?.optString("message")
                }.getOrNull().orEmpty()
                val msg = when (status) {
                    401 -> "Hibás API-kulcs (401). Ellenőrizd a Beállításokban."
                    429 -> "Túl sok kérés vagy elfogyott a keret (429)."
                    in 500..599 -> "Az Anthropic most túlterhelt ($status). Próbáld újra később."
                    else -> "Hiba az AI-hívásban ($status): $errMsg"
                }
                throw RuntimeException(msg)
            }
            return JSONObject(respStr)
        } finally {
            conn.disconnect()
        }
    }

    private fun extractStructuredText(resp: JSONObject): JSONObject {
        val stop = resp.optString("stop_reason", "")
        if (stop == "refusal") throw RuntimeException("Az AI ezt a kérést nem dolgozta fel.")
        if (stop == "max_tokens") throw RuntimeException("A válasz túl hosszú lett. Próbáld rövidebb listával.")
        val contentArr = resp.optJSONArray("content") ?: throw RuntimeException("Üres válasz.")
        val sb = StringBuilder()
        for (i in 0 until contentArr.length()) {
            val b = contentArr.optJSONObject(i) ?: continue
            if (b.optString("type") == "text") {
                sb.append(b.optString("text"))
            }
        }
        return JSONObject(sb.toString())
    }

    suspend fun draft(
        apiKey: String,
        model: AIModel,
        imageJpegBytes: ByteArray?,
        instruction: String?,
        currency: CurrencyCode,
        vatRate: BigDecimal,
        language: AppLanguage
    ): AIDraft = withContext(Dispatchers.IO) {
        val key = apiKey.trim()
        if (key.isEmpty()) throw RuntimeException("Nincs megadva Anthropic API-kulcs (Beállítások → AI).")
        val vatStr = vatRate.stripTrailingZeros().toPlainString()
        val system = """
            You turn photos of handwritten or printed lists, receipts, delivery notes, and short spoken or typed instructions into rows for KALK, a tape calculator used by small businesses and restaurants in Hungary.
            Output rules:
            - Each row has a short label (keep units like "kg", "l", "db" in the label) and a formula.
            - formula may contain ONLY digits, a decimal point, spaces, + - * / ( ) and %, or the single word sum.
            - Hungarian numbers use decimal comma and space/dot thousands separators: "1 250" -> 1250, "2,5" -> 2.5.
            - For quantity x unit price write "6 * 890".
            - If the source shows a total, add one final row with kind "total" and formula "sum".
            - Base currency is ${currency.name}; VAT rate is $vatStr%.
            - title: a short name for the sheet (2-4 words) in ${if (language == AppLanguage.HU) "Hungarian" else "English"}.
        """.trimIndent()

        val contentArr = JSONArray()
        if (imageJpegBytes != null && imageJpegBytes.isNotEmpty()) {
            val b64 = Base64.encodeToString(imageJpegBytes, Base64.NO_WRAP)
            contentArr.put(JSONObject().apply {
                put("type", "image")
                put("source", JSONObject().apply {
                    put("type", "base64")
                    put("media_type", "image/jpeg")
                    put("data", b64)
                })
            })
        }
        val ask = instruction?.trim().orEmpty()
        contentArr.put(JSONObject().apply {
            put("type", "text")
            put("text", ask.ifEmpty { "Read every item on this image and turn it into rows." })
        })

        val body = JSONObject().apply {
            put("model", model.raw)
            put("max_tokens", 6000)
            put("system", system)
            put("messages", JSONArray().put(JSONObject().apply {
                put("role", "user")
                put("content", contentArr)
            }))
            put("output_config", JSONObject().apply {
                put("effort", if (model == AIModel.OPUS) "medium" else "low")
                put("format", JSONObject().apply {
                    put("type", "json_schema")
                    put("schema", draftSchemaJson())
                })
            })
            if (model == AIModel.OPUS) put("fallbacks", "default")
        }

        val resp = postAnthropic(key, model, body, timeoutMs = 110_000)
        val parsed = extractStructuredText(resp)
        val linesArr = parsed.optJSONArray("lines") ?: JSONArray()
        val lines = buildList {
            for (i in 0 until linesArr.length()) {
                val o = linesArr.optJSONObject(i) ?: continue
                add(
                    sanitize(
                        AIDraftLine(
                            label = o.optString("label", ""),
                            formula = o.optString("formula", "0"),
                            kind = o.optString("kind", "item")
                        )
                    )
                )
            }
        }
        AIDraft(title = parsed.optString("title", "AI lap"), lines = lines)
    }

    suspend fun advise(
        apiKey: String,
        model: AIModel,
        question: String,
        sheet: CalcSheet,
        evaluated: List<EvaluatedLine>,
        language: AppLanguage
    ): AIAdvice = withContext(Dispatchers.IO) {
        val key = apiKey.trim()
        if (key.isEmpty()) throw RuntimeException("Nincs megadva Anthropic API-kulcs (Beállítások → AI).")
        val contextText = SheetExport.text(sheet, evaluated, language)
        val vatStr = sheet.vatRate.stripTrailingZeros().toPlainString()
        val system = """
            You are KALK's built-in business & pricing assistant inside a tape calculator.
            You see the user's current live sheet and numbers.
            Respond in ${if (language == AppLanguage.HU) "concise, practical Hungarian" else "concise, practical English"}.
            Rules:
            - Give direct, sharp, actionable advice (2-5 short sentences max) in `reply`.
            - Never call contribution margin "profit"; distinguish net revenue, variable costs, and margin.
            - If the user asks to add items, test a discount, or model a scenario, include clean KALK rows in `suggestedLines` using ONLY digits, decimal point, + - * / ( ) % or `sum`. Otherwise return an empty `suggestedLines` array.
            - Base currency: ${sheet.baseCurrency.name}, active VAT: $vatStr%.
        """.trimIndent()

        val userPrompt = "Current sheet:\n$contextText\n\nUser question / request:\n$question"
        val body = JSONObject().apply {
            put("model", model.raw)
            put("max_tokens", 2000)
            put("system", system)
            put("messages", JSONArray().put(JSONObject().apply {
                put("role", "user")
                put("content", JSONArray().put(JSONObject().apply {
                    put("type", "text")
                    put("text", userPrompt)
                }))
            }))
            put("output_config", JSONObject().apply {
                put("effort", "low")
                put("format", JSONObject().apply {
                    put("type", "json_schema")
                    put("schema", adviceSchemaJson())
                })
            })
            if (model == AIModel.OPUS) put("fallbacks", "default")
        }

        val resp = postAnthropic(key, model, body, timeoutMs = 60_000)
        val parsed = extractStructuredText(resp)
        val linesArr = parsed.optJSONArray("suggestedLines") ?: JSONArray()
        val lines = buildList {
            for (i in 0 until linesArr.length()) {
                val o = linesArr.optJSONObject(i) ?: continue
                add(
                    sanitize(
                        AIDraftLine(
                            label = o.optString("label", ""),
                            formula = o.optString("formula", "0"),
                            kind = o.optString("kind", "item")
                        )
                    )
                )
            }
        }
        AIAdvice(reply = parsed.optString("reply", ""), suggestedLines = lines)
    }
}
