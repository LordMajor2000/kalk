package eu.kalkapp.kalk.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.widget.RemoteViews
import eu.kalkapp.kalk.MainActivity
import eu.kalkapp.kalk.R
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.ui.AppTheme
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.math.BigDecimal
import java.math.RoundingMode

object KalkWidgets {
    fun updateAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val sheetIds = mgr.getAppWidgetIds(ComponentName(context, KalkSheetWidgetProvider::class.java))
        if (sheetIds.isNotEmpty()) {
            KalkSheetWidgetProvider.renderWidgets(context, mgr, sheetIds)
        }
        val calcIds = mgr.getAppWidgetIds(ComponentName(context, KalkQuickCalcWidgetProvider::class.java))
        if (calcIds.isNotEmpty()) {
            KalkQuickCalcWidgetProvider.renderWidgets(context, mgr, calcIds)
        }
    }
}

/**
 * Widget 1: Luxury Apple-WidgetKit-grade Live Sheet & FX Summary Card.
 * Renders crisp anti-aliased graphics in the user's active KALK theme + deep-link action pills.
 */
class KalkSheetWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        renderWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun renderWidgets(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            val prefs = context.getSharedPreferences("kalk_prefs", Context.MODE_PRIVATE)
            val lang = AppLanguage.fromCode(prefs.getString("language", "hu") ?: "hu")
            val hu = lang == AppLanguage.HU
            val theme = AppTheme.fromRaw(prefs.getString("theme", "graphite") ?: "graphite")
            val p = theme.palette

            val rateTable = prefs.getString("cached_ecb_rates", null)?.let {
                runCatching { ExchangeRateTable.fromJson(JSONObject(it)) }.getOrNull()
            } ?: ExchangeRateTable.defaultFallback

            val sheetsFile = File(context.filesDir, "sheets_v1.json")
            val sheets = runCatching {
                if (!sheetsFile.exists()) emptyList()
                else {
                    val arr = JSONArray(sheetsFile.readText(Charsets.UTF_8))
                    buildList {
                        for (i in 0 until arr.length()) {
                            arr.optJSONObject(i)?.let { add(CalcSheet.fromJson(it)) }
                        }
                    }
                }
            }.getOrDefault(emptyList())

            val activeId = prefs.getString("activeSheetId", null)
            val sheet = sheets.firstOrNull { it.id == activeId }
                ?: sheets.firstOrNull()
                ?: SheetTemplate.WEBSHOP_PRICING.makeSheet(CurrencyCode.HUF, BigDecimal("27"), lang)

            val evs = DecimalEngine.evaluate(sheet, rateTable)
            val hero = evs.lastOrNull { it.line.isHighlightedResult && it.roundedValue != null }
                ?: evs.lastOrNull { it.roundedValue != null }
            val heroVal = hero?.let { Formatting.formatLineValue(it, lang) } ?: "0 Ft"
            val heroLbl = hero?.line?.label?.ifBlank { if (hu) "Fő eredmény" else "Main result" } ?: ""
            val eurHuf = Formatting.formatDecimal(rateTable.rate(CurrencyCode.EUR, CurrencyCode.HUF), 2, 2, lang)

            val bmp = drawLuxurySheetBitmap(
                theme = theme,
                sheet = sheet,
                evs = evs,
                heroVal = heroVal,
                heroLbl = heroLbl,
                eurHuf = eurHuf,
                lang = lang
            )

            for (id in ids) {
                val rv = RemoteViews(context.packageName, R.layout.widget_sheet)
                rv.setImageViewBitmap(R.id.widget_canvas_img, bmp)
                rv.setOnClickPendingIntent(R.id.widget_root, modeIntent(context, "CALCULATOR", 100 + id))
                rv.setOnClickPendingIntent(R.id.widget_btn_simple, modeIntent(context, "SIMPLE", 200 + id))
                rv.setOnClickPendingIntent(R.id.widget_btn_tape, modeIntent(context, "CALCULATOR", 300 + id))
                rv.setOnClickPendingIntent(R.id.widget_btn_fx, modeIntent(context, "FX", 400 + id))
                rv.setOnClickPendingIntent(R.id.widget_btn_ai, modeIntent(context, "AI", 500 + id))
                mgr.updateAppWidget(id, rv)
            }
        }

        private fun modeIntent(context: Context, target: String, reqCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("kalk_target", target)
            }
            return PendingIntent.getActivity(
                context,
                reqCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun drawLuxurySheetBitmap(
            theme: AppTheme,
            sheet: CalcSheet,
            evs: List<EvaluatedLine>,
            heroVal: String,
            heroLbl: String,
            eurHuf: String,
            lang: AppLanguage
        ): Bitmap {
            val w = 920
            val h = 440
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            val p = theme.palette
            val hu = lang == AppLanguage.HU

            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            // Outer rounded squircle background
            paint.color = p.bgHex
            c.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), 56f, 56f, paint)

            // Subtle outer border
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 3f
            paint.color = if (p.isDark) 0x22FFFFFF else 0x22000000
            c.drawRoundRect(RectF(1.5f, 1.5f, w - 1.5f, h - 1.5f), 56f, 56f, paint)
            paint.style = Paint.Style.FILL

            // Left Column: KALK Mark + Sheet Title + Giant Hero Value + Action Pills
            paint.color = p.inkHex
            c.drawRoundRect(RectF(42f, 38f, 68f, 44f), 3f, 3f, paint)
            paint.color = p.accentHex
            c.drawRoundRect(RectF(48f, 49f, 74f, 55f), 3f, 3f, paint)

            val monoBold = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            val sansBold = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            val sansMed = Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)

            paint.typeface = monoBold
            paint.textSize = 24f
            paint.color = p.accentHex
            c.drawText("KALK", 86f, 54f, paint)

            paint.color = if (p.isDark) 0xFF8E8982.toInt() else 0xFF6E675E.toInt()
            paint.textSize = 22f
            val vatTxt = "ÁFA ${Formatting.formatDecimal(sheet.vatRate, 1, 0, lang)}%"
            c.drawText("· $vatTxt", 160f, 54f, paint)

            // Sheet Title
            paint.typeface = sansBold
            paint.textSize = 30f
            paint.color = p.inkHex
            val shortTitle = if (sheet.title.length > 20) sheet.title.take(19) + "…" else sheet.title
            c.drawText(shortTitle, 42f, 110f, paint)

            // Giant Hero Result
            paint.typeface = monoBold
            paint.textSize = if (heroVal.length > 12) 48f else 58f
            paint.color = p.inkHex
            c.drawText(heroVal, 42f, 184f, paint)

            // Hero Label
            paint.typeface = sansBold
            paint.textSize = 23f
            paint.color = p.accentHex
            val shortHeroLbl = if (heroLbl.length > 24) heroLbl.take(23) + "…" else heroLbl
            c.drawText(shortHeroLbl, 42f, 224f, paint)

            // Bottom Action Pills rendered crisp on canvas (aligned with RemoteViews hit boxes)
            val pills = listOf(
                if (hu) "Számol" else "Calc",
                if (hu) "Szalag" else "Tape",
                "FX",
                "✨ AI"
            )
            var px = 42f
            pills.forEachIndexed { i, lbl ->
                val pw = if (i < 2) 116f else 88f
                paint.color = if (i == 1) p.accentHex else p.surfaceHex
                c.drawRoundRect(RectF(px, 344f, px + pw, 398f), 27f, 27f, paint)
                paint.typeface = sansBold
                paint.textSize = 21f
                paint.textAlign = Paint.Align.CENTER
                paint.color = if (i == 1) (if (p.isDark && theme != AppTheme.OBSIDIAN && theme != AppTheme.TITANIUM) 0xFF140A05.toInt() else Color.WHITE) else p.inkHex
                c.drawText(lbl, px + pw / 2f, 378f, paint)
                paint.textAlign = Paint.Align.LEFT
                px += pw + 12f
            }

            // Right Column: Top 3 Rows Cards + Live EKB EUR/HUF Footer
            val rightLeft = 486f
            val rightRight = w - 38f
            var ry = 38f
            evs.take(3).forEach { ev ->
                paint.color = p.surfaceHex
                c.drawRoundRect(RectF(rightLeft, ry, rightRight, ry + 84f), 22f, 22f, paint)

                paint.typeface = sansMed
                paint.textSize = 22f
                paint.color = if (p.isDark) 0xFFA8A29A.toInt() else 0xFF5E574C.toInt()
                val rLbl = ev.line.label.ifBlank { ev.line.formula }.let {
                    if (it.length > 15) it.take(14) + "…" else it
                }
                c.drawText(rLbl, rightLeft + 20f, ry + 50f, paint)

                paint.typeface = monoBold
                paint.textSize = 23f
                paint.textAlign = Paint.Align.RIGHT
                paint.color = if (ev.line.isHighlightedResult) p.accentHex else p.inkHex
                c.drawText(Formatting.formatLineValue(ev, lang), rightRight - 20f, ry + 50f, paint)
                paint.textAlign = Paint.Align.LEFT

                ry += 96f
            }

            // EKB EUR/HUF pill at bottom right
            paint.color = p.surfaceHex
            c.drawRoundRect(RectF(rightLeft, 344f, rightRight, 398f), 27f, 27f, paint)
            paint.typeface = monoBold
            paint.textSize = 21f
            paint.color = if (p.isDark) 0xFFA8A29A.toInt() else 0xFF5E574C.toInt()
            c.drawText("1 EUR (EKB)", rightLeft + 22f, 378f, paint)
            paint.textAlign = Paint.Align.RIGHT
            paint.color = p.accentHex
            c.drawText("$eurHuf Ft", rightRight - 22f, 378f, paint)

            return bmp
        }
    }
}

/**
 * Widget 2: Interactive Live Calculator & Single-Apply VAT Widget!
 * Works directly on the Home Screen OR Z Flip5 Cover Screen widget page without launching the app!
 */
class KalkQuickCalcWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        renderWidgets(context, appWidgetManager, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_KEY) {
            val key = intent.getStringExtra(EXTRA_KEY) ?: return
            handleWidgetKey(context, key)
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, KalkQuickCalcWidgetProvider::class.java))
            renderWidgets(context, mgr, ids)
        }
    }

    companion object {
        const val ACTION_KEY = "eu.kalkapp.kalk.WIDGET_CALC_KEY"
        const val EXTRA_KEY = "key"

        private fun handleWidgetKey(context: Context, key: String) {
            val prefs = context.getSharedPreferences("kalk_widget_calc", Context.MODE_PRIVATE)
            val appPrefs = context.getSharedPreferences("kalk_prefs", Context.MODE_PRIVATE)
            val vat = appPrefs.getString("defaultVAT", "27")?.toBigDecimalOrNull() ?: BigDecimal("27")

            var expr = prefs.getString("expr", "0") ?: "0"
            var vatState = prefs.getString("vatState", "NONE") ?: "NONE"
            var baseRaw = prefs.getString("baseRaw", null)
            var justEval = prefs.getBoolean("justEval", false)

            fun resetVat() {
                vatState = "NONE"
                baseRaw = null
            }

            when (key) {
                "AC" -> {
                    expr = "0"
                    justEval = false
                    resetVat()
                }
                "BS" -> {
                    resetVat()
                    expr = if (justEval || expr.length <= 1) "0" else expr.dropLast(1)
                    justEval = false
                }
                "+", "-", "*", "/" -> {
                    resetVat()
                    justEval = false
                    val t = expr.trimEnd()
                    expr = if (t.isNotEmpty() && "+-*/".contains(t.last())) t.dropLast(1) + key else "$t$key"
                }
                "." -> {
                    resetVat()
                    if (justEval) {
                        expr = "0."
                        justEval = false
                    } else {
                        val lastNum = expr.takeLastWhile { it.isDigit() || it == '.' }
                        if (!lastNum.contains('.')) expr += "."
                    }
                }
                "=" -> {
                    val res = DecimalEngine.evaluateSimple(expr, vat).value
                    if (res != null) {
                        expr = Formatting.formatInputPlain(res)
                        justEval = true
                        resetVat()
                    }
                }
                "ADD_VAT" -> {
                    if (vatState == "ADDED") return
                    if (vatState == "STRIPPED" && baseRaw != null) {
                        expr = baseRaw!!
                        resetVat()
                        justEval = true
                    } else {
                        val v = DecimalEngine.evaluateSimple(expr, vat).value ?: return
                        baseRaw = Formatting.formatInputPlain(v)
                        val factor = BigDecimal.ONE.add(vat.divide(BigDecimal(100), 8, RoundingMode.HALF_UP))
                        expr = Formatting.formatInputPlain(v.multiply(factor))
                        vatState = "ADDED"
                        justEval = true
                    }
                }
                "SUB_VAT" -> {
                    if (vatState == "STRIPPED") return
                    if (vatState == "ADDED" && baseRaw != null) {
                        expr = baseRaw!!
                        resetVat()
                        justEval = true
                    } else {
                        val v = DecimalEngine.evaluateSimple(expr, vat).value ?: return
                        baseRaw = Formatting.formatInputPlain(v)
                        val factor = BigDecimal.ONE.add(vat.divide(BigDecimal(100), 8, RoundingMode.HALF_UP))
                        if (factor.compareTo(BigDecimal.ZERO) != 0) {
                            expr = Formatting.formatInputPlain(v.divide(factor, 8, RoundingMode.HALF_UP))
                            vatState = "STRIPPED"
                            justEval = true
                        }
                    }
                }
                else -> {
                    // Digit
                    resetVat()
                    expr = if (justEval || expr == "0") key else expr + key
                    justEval = false
                }
            }

            prefs.edit()
                .putString("expr", expr)
                .putString("vatState", vatState)
                .putString("baseRaw", baseRaw)
                .putBoolean("justEval", justEval)
                .apply()
        }

        fun renderWidgets(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            val prefs = context.getSharedPreferences("kalk_widget_calc", Context.MODE_PRIVATE)
            val appPrefs = context.getSharedPreferences("kalk_prefs", Context.MODE_PRIVATE)
            val lang = AppLanguage.fromCode(appPrefs.getString("language", "hu") ?: "hu")
            val vat = appPrefs.getString("defaultVAT", "27")?.toBigDecimalOrNull() ?: BigDecimal("27")
            val vatStr = Formatting.formatDecimal(vat, 1, 0, lang)

            val expr = prefs.getString("expr", "0") ?: "0"
            val vatState = prefs.getString("vatState", "NONE") ?: "NONE"
            val eval = DecimalEngine.evaluateSimple(expr, vat).value
            val display = if (eval != null && expr.drop(1).none { "+-*/".contains(it) }) {
                Formatting.formatDecimal(eval, 4, 0, lang)
            } else {
                DecimalEngine.prettifyOperators(expr)
            }

            val buttonMap = mapOf(
                R.id.wkey_ac to "AC",
                R.id.wkey_bs to "BS",
                R.id.wkey_add_vat to "ADD_VAT",
                R.id.wkey_sub_vat to "SUB_VAT",
                R.id.wkey_7 to "7",
                R.id.wkey_8 to "8",
                R.id.wkey_9 to "9",
                R.id.wkey_div to "/",
                R.id.wkey_4 to "4",
                R.id.wkey_5 to "5",
                R.id.wkey_6 to "6",
                R.id.wkey_mul to "*",
                R.id.wkey_1 to "1",
                R.id.wkey_2 to "2",
                R.id.wkey_3 to "3",
                R.id.wkey_sub to "-",
                R.id.wkey_0 to "0",
                R.id.wkey_dot to ".",
                R.id.wkey_eq to "=",
                R.id.wkey_add to "+"
            )

            for (id in ids) {
                val rv = RemoteViews(context.packageName, R.layout.widget_quick_calc)
                rv.setTextViewText(R.id.wcalc_display, display)
                rv.setTextViewText(
                    R.id.wkey_add_vat,
                    if (vatState == "ADDED") "✓+$vatStr%" else "+$vatStr%"
                )
                rv.setTextViewText(
                    R.id.wkey_sub_vat,
                    if (vatState == "STRIPPED") "✓−$vatStr%" else "−$vatStr%"
                )
                rv.setTextViewText(R.id.wkey_dot, if (lang == AppLanguage.HU) "," else ".")

                // Tapping KALK title opens full app with synced value
                val openIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra("kalk_target", "SIMPLE")
                    putExtra("kalk_prefill_calc", expr)
                }
                rv.setOnClickPendingIntent(
                    R.id.wcalc_header,
                    PendingIntent.getActivity(
                        context,
                        900 + id,
                        openIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                )

                var reqOffset = 1000 + id * 30
                buttonMap.forEach { (viewId, keyCode) ->
                    val bcast = Intent(context, KalkQuickCalcWidgetProvider::class.java).apply {
                        action = ACTION_KEY
                        putExtra(EXTRA_KEY, keyCode)
                    }
                    val pi = PendingIntent.getBroadcast(
                        context,
                        reqOffset++,
                        bcast,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    rv.setOnClickPendingIntent(viewId, pi)
                }

                mgr.updateAppWidget(id, rv)
            }
        }
    }
}
