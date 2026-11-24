package eu.kalkapp.kalk.engine

import java.math.BigDecimal
import java.math.RoundingMode

/**
 * Pure BigDecimal live tape & calculator engine matching iOS KalkCore/DecimalEngine 1:1.
 * Supports:
 * - UUID row references (`@{UUID}`)
 * - `sum` / `osszesen` / `összesen`, `prev` / `elozo` / `előző`, `vat` / `afa` / `áfa`
 * - Space thousands grouping (`"1 200"`, `"12 500 000,50"`)
 * - Contextual `%` (`1000 + 27% = 1270`, `100 + 50% * 200 = 200`, `1000 * 27% = 270`)
 * - Smart insertion before the first matching `sum` row (`insertionIndexForNewItem`)
 * - Cross-currency tape evaluation via `ExchangeRateTable`
 */
object DecimalEngine {

    data class EvalResult(val value: BigDecimal?, val error: String? = null)

    private sealed class TokenRef {
        data class LineID(val id: String) : TokenRef()
        data object Prev : TokenRef()
        data object Sum : TokenRef()
        data object Vat : TokenRef()
    }

    private sealed class Token {
        data class Num(val v: BigDecimal) : Token()
        data class Op(val c: Char) : Token()
        data class Ref(val ref: TokenRef) : Token()
    }

    private val uuidTokenRegex = Regex("""@\{([0-9A-Fa-f\-]{36})\}""")
    private val sumWordRegex = Regex("""(?<![\p{L}\p{N}_])(sum|osszesen|összesen)(?![\p{L}\p{N}_])""", RegexOption.IGNORE_CASE)
    private val prevWordRegex = Regex("""(?<![\p{L}\p{N}_])(prev|elozo|előző)(?![\p{L}\p{N}_])""", RegexOption.IGNORE_CASE)

    fun token(lineId: String): String = "@{$lineId}"

    fun round(value: BigDecimal, scale: Int, mode: RoundingMode = RoundingMode.HALF_UP): BigDecimal =
        value.setScale(scale, mode)

    fun displayFormula(formula: String, lines: List<TapeLine>): String {
        val indexById = lines.mapIndexed { idx, line -> line.id.lowercase() to (idx + 1) }.toMap()
        val lineById = lines.associateBy { it.id.lowercase() }

        val replaced = uuidTokenRegex.replace(formula) { match ->
            val id = match.groupValues[1].lowercase()
            val refLine = lineById[id]
            when {
                refLine != null && refLine.label.isNotBlank() -> refLine.label.trim()
                indexById[id] != null -> String.format("#%02d", indexById[id])
                else -> "?"
            }
        }
        return prettifyOperators(replaced)
    }

    fun prettifyOperators(s: String): String =
        s.replace("*", " × ")
            .replace("/", " ÷ ")
            .replace("+", " + ")
            .replace(" - ", " − ")
            .split(Regex("\\s+"))
            .filter { it.isNotEmpty() }
            .joinToString(" ")

    fun formulaUsesSum(formula: String): Boolean = sumWordRegex.containsMatchIn(formula)

    fun formulaUsesPrev(formula: String): Boolean = prevWordRegex.containsMatchIn(formula)

    fun isStandaloneItem(line: TapeLine): Boolean {
        if (line.isHighlightedResult) return false
        if (line.formula.contains("@{")) return false
        if (formulaUsesSum(line.formula) || formulaUsesPrev(line.formula)) return false
        return true
    }

    fun formatsMatchForSum(a: LineFormat, b: LineFormat): Boolean = when {
        a is LineFormat.Currency && b is LineFormat.Currency -> true
        a is LineFormat.Number && b is LineFormat.Number -> true
        a is LineFormat.Percent && b is LineFormat.Percent -> true
        else -> false
    }

    fun insertionIndexForNewItem(lines: List<TapeLine>, newLine: TapeLine): Int {
        if (!isStandaloneItem(newLine)) return lines.size
        val sumIdx = lines.indexOfFirst { row ->
            formulaUsesSum(row.formula) && formatsMatchForSum(row.format, newLine.format)
        }
        return if (sumIdx >= 0) sumIdx else lines.size
    }

    fun evaluate(
        sheet: CalcSheet,
        rates: ExchangeRateTable = ExchangeRateTable.defaultFallback
    ): List<EvaluatedLine> {
        val results = mutableListOf<EvaluatedLine>()
        val valueById = mutableMapOf<String, Pair<BigDecimal, LineFormat>>()
        var lastValid: Pair<BigDecimal, LineFormat>? = null

        for (line in sheet.lines) {
            val lookup: (TokenRef) -> BigDecimal? = { ref ->
                when (ref) {
                    is TokenRef.LineID -> {
                        val entry = valueById[ref.id.lowercase()]
                        entry?.let { convertIfNeeded(it.first, it.second, line.format, rates) }
                    }
                    TokenRef.Prev -> {
                        lastValid?.let { convertIfNeeded(it.first, it.second, line.format, rates) }
                    }
                    TokenRef.Vat -> sheet.vatRate
                    TokenRef.Sum -> {
                        var total = BigDecimal.ZERO
                        for (prev in results) {
                            if (!isStandaloneItem(prev.line)) continue
                            if (!formatsMatchForSum(prev.line.format, line.format)) continue
                            val v = prev.rawValue ?: continue
                            total = total.add(convertIfNeeded(v, prev.line.format, line.format, rates))
                        }
                        total
                    }
                }
            }

            val eval = evaluateInternal(line.formula, lookup)
            val scale = when (val fmt = line.format) {
                is LineFormat.Currency -> fmt.code.defaultScale
                LineFormat.Percent -> 1
                LineFormat.Number -> 2
            }
            val rounded = eval.value?.let { round(it, scale) }
            results.add(EvaluatedLine(line = line, rawValue = eval.value, roundedValue = rounded, error = eval.error))

            if (eval.value != null) {
                valueById[line.id.lowercase()] = eval.value to line.format
                lastValid = eval.value to line.format
            }
        }
        return results
    }

    fun evaluateDraft(
        formula: String,
        sheet: CalcSheet,
        evaluatedAbove: List<EvaluatedLine>,
        targetFormat: LineFormat = LineFormat.Currency(sheet.baseCurrency),
        rates: ExchangeRateTable = ExchangeRateTable.defaultFallback
    ): EvalResult {
        val valueById = evaluatedAbove.mapNotNull { ev ->
            ev.rawValue?.let { ev.line.id.lowercase() to (it to ev.line.format) }
        }.toMap()
        val lastValid = evaluatedAbove.lastOrNull { it.rawValue != null }?.let { it.rawValue!! to it.line.format }

        val lookup: (TokenRef) -> BigDecimal? = { ref ->
            when (ref) {
                is TokenRef.LineID -> valueById[ref.id.lowercase()]?.let { convertIfNeeded(it.first, it.second, targetFormat, rates) }
                TokenRef.Prev -> lastValid?.let { convertIfNeeded(it.first, it.second, targetFormat, rates) }
                TokenRef.Vat -> sheet.vatRate
                TokenRef.Sum -> {
                    var total = BigDecimal.ZERO
                    for (prev in evaluatedAbove) {
                        if (!isStandaloneItem(prev.line)) continue
                        if (!formatsMatchForSum(prev.line.format, targetFormat)) continue
                        val v = prev.rawValue ?: continue
                        total = total.add(convertIfNeeded(v, prev.line.format, targetFormat, rates))
                    }
                    total
                }
            }
        }
        return evaluateInternal(formula, lookup)
    }

    fun evaluateSimple(
        expression: String,
        vatRate: BigDecimal = BigDecimal("27"),
        prev: BigDecimal? = null,
        sum: BigDecimal? = null
    ): EvalResult {
        return evaluateInternal(expression) { ref ->
            when (ref) {
                is TokenRef.LineID -> null
                TokenRef.Prev -> prev
                TokenRef.Sum -> sum ?: BigDecimal.ZERO
                TokenRef.Vat -> vatRate
            }
        }
    }

    private fun convertIfNeeded(
        value: BigDecimal,
        from: LineFormat,
        to: LineFormat,
        rates: ExchangeRateTable
    ): BigDecimal {
        if (from is LineFormat.Currency && to is LineFormat.Currency && from.code != to.code) {
            return rates.convert(value, from.code, to.code)
        }
        return value
    }

    private fun isThousandsSpace(s: String, idx: Int): Boolean {
        if (idx >= s.length || s[idx] != ' ') return false
        if (idx + 3 >= s.length) return false
        for (k in 1..3) {
            if (!s[idx + k].isDigit()) return false
        }
        if (idx + 4 < s.length && s[idx + 4].isDigit()) return false
        return true
    }

    private fun tokenize(expr: String): List<Token> {
        val norm = expr
            .replace('\u202F', ' ')
            .replace('\u00A0', ' ')
            .replace('×', '*')
            .replace('÷', '/')
            .replace('−', '-')
            .replace(',', '.')

        val tokens = mutableListOf<Token>()
        var i = 0
        while (i < norm.length) {
            val ch = norm[i]
            if (ch.isWhitespace()) {
                i++
                continue
            }
            if (ch == '@') {
                if (i + 1 < norm.length && norm[i + 1] == '{') {
                    val closeIdx = norm.indexOf('}', i + 2)
                    if (closeIdx > i + 2) {
                        val idStr = norm.substring(i + 2, closeIdx)
                        tokens.add(Token.Ref(TokenRef.LineID(idStr)))
                        i = closeIdx + 1
                        continue
                    }
                }
                throw IllegalArgumentException("Invalid @ reference")
            }
            if (ch.isDigit() || ch == '.') {
                val sb = StringBuilder()
                var hasDot = false
                while (i < norm.length) {
                    val c = norm[i]
                    when {
                        c.isDigit() -> {
                            sb.append(c)
                            i++
                        }
                        c == '.' && !hasDot -> {
                            hasDot = true
                            sb.append(c)
                            i++
                        }
                        c == ' ' && !hasDot && sb.isNotEmpty() && isThousandsSpace(norm, i) -> {
                            i++
                        }
                        else -> break
                    }
                }
                val numStr = sb.toString()
                val bd = numStr.toBigDecimalOrNull() ?: throw IllegalArgumentException("Invalid number")
                tokens.add(Token.Num(bd))
                continue
            }
            if ("+-*/()%".indexOf(ch) >= 0) {
                tokens.add(Token.Op(ch))
                i++
                continue
            }
            if (ch.isLetter() || ch == '_') {
                val sb = StringBuilder()
                while (i < norm.length && (norm[i].isLetterOrDigit() || norm[i] == '_')) {
                    sb.append(norm[i])
                    i++
                }
                when (sb.toString().lowercase()) {
                    "vat", "afa", "áfa" -> tokens.add(Token.Ref(TokenRef.Vat))
                    "prev", "elozo", "előző" -> tokens.add(Token.Ref(TokenRef.Prev))
                    "sum", "osszesen", "összesen" -> tokens.add(Token.Ref(TokenRef.Sum))
                    else -> throw IllegalArgumentException("Unknown symbol")
                }
                continue
            }
            throw IllegalArgumentException("Invalid char")
        }
        return tokens
    }

    private fun evaluateInternal(
        expression: String,
        lookup: (TokenRef) -> BigDecimal?
    ): EvalResult {
        val trimmed = expression.trim()
        if (trimmed.isEmpty()) return EvalResult(null)

        return try {
            val tokens = tokenize(trimmed)
            if (tokens.isEmpty()) return EvalResult(null)
            var pos = 0

            fun peek(): Token? = if (pos < tokens.size) tokens[pos] else null
            fun consume(): Token = tokens[pos++]

            val parser = object {
                fun parsePrimary(): BigDecimal {
                    val tok = peek() ?: throw IllegalArgumentException("Incomplete")
                    return when (tok) {
                        is Token.Num -> {
                            consume()
                            tok.v
                        }
                        is Token.Ref -> {
                            consume()
                            lookup(tok.ref) ?: throw IllegalArgumentException("Missing reference")
                        }
                        is Token.Op -> when (tok.c) {
                            '+' -> {
                                consume()
                                parsePrimary()
                            }
                            '-' -> {
                                consume()
                                parsePrimary().negate()
                            }
                            '(' -> {
                                consume()
                                val v = parseAddSub()
                                val close = peek()
                                if (close is Token.Op && close.c == ')') {
                                    consume()
                                }
                                v
                            }
                            else -> throw IllegalArgumentException("Unexpected op")
                        }
                    }
                }

                fun parseMulDivWithPercent(): Pair<BigDecimal, Boolean> {
                    var left = parsePrimary()
                    var standalonePercent = false

                    if (peek() == Token.Op('%')) {
                        consume()
                        val next = peek()
                        val followedByMulDiv = next is Token.Op && (next.c == '*' || next.c == '/')
                        if (!followedByMulDiv) {
                            standalonePercent = true
                        } else {
                            left = left.divide(BigDecimal(100), 10, RoundingMode.HALF_UP)
                        }
                    }

                    while (true) {
                        val op = peek()
                        if (op is Token.Op && (op.c == '*' || op.c == '/')) {
                            standalonePercent = false
                            consume()
                            var right = parsePrimary()
                            if (peek() == Token.Op('%')) {
                                consume()
                                right = right.divide(BigDecimal(100), 10, RoundingMode.HALF_UP)
                            }
                            left = if (op.c == '*') {
                                left.multiply(right)
                            } else {
                                if (right.compareTo(BigDecimal.ZERO) == 0) throw ArithmeticException("÷0")
                                left.divide(right, 10, RoundingMode.HALF_UP)
                            }
                        } else {
                            break
                        }
                    }
                    return left to standalonePercent
                }

                fun parseAddSub(): BigDecimal {
                    val (firstVal, firstPct) = parseMulDivWithPercent()
                    var left = if (firstPct) firstVal.divide(BigDecimal(100), 10, RoundingMode.HALF_UP) else firstVal

                    while (true) {
                        val op = peek()
                        if (op is Token.Op && (op.c == '+' || op.c == '-')) {
                            consume()
                            val (rightVal, rightPct) = parseMulDivWithPercent()
                            val effectiveRight = if (rightPct) {
                                left.multiply(rightVal.divide(BigDecimal(100), 10, RoundingMode.HALF_UP))
                            } else {
                                rightVal
                            }
                            left = if (op.c == '+') left.add(effectiveRight) else left.subtract(effectiveRight)
                        } else {
                            break
                        }
                    }
                    return left
                }
            }

            val res = parser.parseAddSub()
            if (pos < tokens.size) return EvalResult(null, "Syntax error")
            EvalResult(res)
        } catch (e: ArithmeticException) {
            EvalResult(null, e.message ?: "Math error")
        } catch (e: Exception) {
            EvalResult(null, e.message)
        }
    }
}
