package eu.kalkapp.kalk.engine

import java.math.BigDecimal
import java.math.MathContext
import java.math.RoundingMode
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale
import java.util.UUID

enum class CurrencyCode(val symbol: String, val isSuffix: Boolean, val scale: Int) {
    HUF("Ft", true, 0),
    EUR("€", false, 2),
    USD("$", false, 2),
    GBP("£", false, 2),
    CHF("CHF", true, 2),
}

data class TapeLine(
    val id: String = UUID.randomUUID().toString(),
    val label: String = "",
    val formula: String = "",
    val isHighlighted: Boolean = false,
    val isPercent: Boolean = false,
)

data class EvaluatedLine(
    val line: TapeLine,
    val value: BigDecimal?,
)

/**
 * Pure BigDecimal recursive-descent expression & live tape evaluator
 * mirroring KalkCore's DecimalEngine for 100% financial precision.
 */
object DecimalEngine {
    private val MC = MathContext(16, RoundingMode.HALF_UP)

    fun evaluateExpression(expr: String, refs: Map<String, BigDecimal> = emptyMap()): BigDecimal? {
        val cleaned = expr
            .replace("×", "*")
            .replace("÷", "/")
            .replace("−", "-")
            .replace(",", ".")
            .replace("\u202F", "")
            .trim()
        if (cleaned.isEmpty()) return null

        return try {
            val tokens = tokenize(cleaned)
            if (tokens.isEmpty()) return null
            val parser = object {
                var pos = 0
                fun peek(): String? = tokens.getOrNull(pos)
                fun consume(): String = tokens[pos++]

                fun parseAddSub(): BigDecimal {
                    var left = parseMulDiv()
                    while (peek() == "+" || peek() == "-") {
                        val op = consume()
                        var right = parseUnary()
                        val isPercent = if (peek() == "%") {
                            consume()
                            if (peek() == "*" || peek() == "/") {
                                right = right.divide(BigDecimal(100), MC)
                                while (peek() == "*" || peek() == "/") {
                                    val mulOp = consume()
                                    var r2 = parseUnary()
                                    if (peek() == "%") {
                                        consume(); r2 = r2.divide(BigDecimal(100), MC)
                                    }
                                    right = if (mulOp == "*") right.multiply(r2, MC) else right.divide(r2, MC)
                                }
                                false
                            } else {
                                true
                            }
                        } else {
                            while (peek() == "*" || peek() == "/") {
                                val mulOp = consume()
                                var r2 = parseUnary()
                                if (peek() == "%") {
                                    consume(); r2 = r2.divide(BigDecimal(100), MC)
                                }
                                right = if (mulOp == "*") right.multiply(r2, MC) else right.divide(r2, MC)
                            }
                            false
                        }
                        val adj = if (isPercent) left.multiply(right, MC).divide(BigDecimal(100), MC) else right
                        left = if (op == "+") left.add(adj, MC) else left.subtract(adj, MC)
                    }
                    return left
                }

                fun parseMulDiv(): BigDecimal {
                    var left = parseUnary()
                    if (peek() == "%") {
                        consume()
                        left = left.divide(BigDecimal(100), MC)
                    }
                    while (peek() == "*" || peek() == "/") {
                        val op = consume()
                        var right = parseUnary()
                        if (peek() == "%") {
                            consume()
                            right = right.divide(BigDecimal(100), MC)
                        }
                        left = if (op == "*") left.multiply(right, MC)
                        else {
                            if (right.compareTo(BigDecimal.ZERO) == 0) throw ArithmeticException()
                            left.divide(right, MC)
                        }
                    }
                    return left
                }

                fun parseUnary(): BigDecimal {
                    val t = peek()
                    if (t == "+" || t == "-") {
                        consume()
                        val v = parseUnary()
                        return if (t == "-") v.negate() else v
                    }
                    return parsePrimary()
                }

                fun parsePrimary(): BigDecimal {
                    val t = peek() ?: throw IllegalArgumentException()
                    if (t == "(") {
                        consume()
                        val v = parseAddSub()
                        if (peek() == ")") consume()
                        return v
                    }
                    consume()
                    refs[t.lowercase()]?.let { return it }
                    return BigDecimal(t, MC)
                }
            }

            val result = parser.parseAddSub()
            if (parser.peek() != null) null else result
        } catch (_: Exception) {
            null
        }
    }

    fun evaluateTape(lines: List<TapeLine>, vatRate: BigDecimal = BigDecimal(27)): List<EvaluatedLine> {
        val out = mutableListOf<EvaluatedLine>()
        val refs = mutableMapOf<String, BigDecimal>("vat" to vatRate)
        var lastVal: BigDecimal? = null

        for ((idx, line) in lines.withIndex()) {
            val sum = out.filter { it.value != null && !it.line.isHighlighted }
                .fold(BigDecimal.ZERO) { acc, e -> acc.add(e.value!!, MC) }
            refs["sum"] = sum
            if (lastVal != null) refs["prev"] = lastVal!!

            val value = evaluateExpression(line.formula, refs)
            out.add(EvaluatedLine(line, value))
            if (value != null) {
                lastVal = value
                refs["s${idx + 1}"] = value
                val norm = line.label.trim().lowercase().replace(Regex("\\s+"), "_")
                if (norm.isNotEmpty()) refs[norm] = value
            }
        }
        return out
    }

    fun applyVAT(value: BigDecimal, vatRate: BigDecimal, add: Boolean): BigDecimal {
        val factor = BigDecimal.ONE.add(vatRate.divide(BigDecimal(100), MC), MC)
        return if (add) value.multiply(factor, MC) else value.divide(factor, MC)
    }

    fun format(value: BigDecimal?, currency: CurrencyCode? = null, isPercent: Boolean = false): String {
        if (value == null) return "—"
        val scale = when {
            isPercent -> 1
            currency != null -> currency.scale
            else -> 2
        }
        val rounded = value.setScale(scale, RoundingMode.HALF_UP)
        val symbols = DecimalFormatSymbols(Locale("hu", "HU")).apply {
            groupingSeparator = '\u202F'
            decimalSeparator = ','
        }
        val pattern = if (scale == 0) "#,##0" else "#,##0." + "#".repeat(scale)
        val num = DecimalFormat(pattern, symbols).format(rounded)
        return when {
            isPercent -> "$num%"
            currency == null -> num
            currency.isSuffix -> "$num ${currency.symbol}"
            else -> "${currency.symbol}$num"
        }
    }

    private fun tokenize(s: String): List<String> {
        val tokens = mutableListOf<String>()
        var i = 0
        while (i < s.length) {
            val c = s[i]
            when {
                c.isWhitespace() -> i++
                c in "+-*/()%" -> { tokens.add(c.toString()); i++ }
                c.isDigit() || c == '.' -> {
                    val sb = StringBuilder()
                    var hasDot = false
                    while (i < s.length) {
                        val ch = s[i]
                        if (ch.isDigit()) {
                            sb.append(ch); i++
                        } else if (ch == '.' && !hasDot) {
                            hasDot = true; sb.append(ch); i++
                        } else if (ch == ' ' && !hasDot && sb.isNotEmpty()
                            && i + 3 < s.length
                            && s[i + 1].isDigit() && s[i + 2].isDigit() && s[i + 3].isDigit()
                            && (i + 4 >= s.length || !s[i + 4].isDigit())
                        ) {
                            i++
                        } else {
                            break
                        }
                    }
                    tokens.add(sb.toString())
                }
                c.isLetter() || c == '_' -> {
                    val start = i
                    while (i < s.length && (s[i].isLetterOrDigit() || s[i] == '_')) i++
                    tokens.add(s.substring(start, i))
                }
                else -> i++
            }
        }
        return tokens
    }
}
