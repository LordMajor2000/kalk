import Foundation

/// Pure Decimal expression & live tape evaluator.
/// Uses explicit rounding rules and UUID-based row references (`@{UUID}`)
/// so renaming any row label never breaks formulas.
public enum DecimalEngine {
    public static func round(
        _ value: Decimal,
        scale: Int,
        mode: NSDecimalNumber.RoundingMode = .plain
    ) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, mode)
        return result
    }

    public static func token(for lineID: UUID) -> String {
        "@{\(lineID.uuidString)}"
    }

    /// Replaces `@{UUID}` tokens with the referenced line's current human-readable label
    /// (falling back to `#01`, `#02` if unnamed).
    public static func displayFormula(_ formula: String, lines: [TapeLine]) -> String {
        let indexByID = Dictionary(uniqueKeysWithValues: lines.enumerated().map { ($0.element.id, $0.offset + 1) })
        let lineByID = Dictionary(uniqueKeysWithValues: lines.map { ($0.id, $0) })

        var output = formula
        let pattern = #"@\{([0-9A-Fa-f\-]{36})\}"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return prettifyOperators(output)
        }

        let nsRange = NSRange(output.startIndex..<output.endIndex, in: output)
        let matches = regex.matches(in: output, range: nsRange).reversed()
        for match in matches {
            guard
                let fullRange = Range(match.range, in: output),
                let idRange = Range(match.range(at: 1), in: output),
                let uuid = UUID(uuidString: String(output[idRange]))
            else { continue }

            let replacement: String
            if let refLine = lineByID[uuid], !refLine.label.trimmingCharacters(in: .whitespaces).isEmpty {
                replacement = refLine.label
            } else if let idx = indexByID[uuid] {
                replacement = String(format: "#%02d", idx)
            } else {
                replacement = "?"
            }
            output.replaceSubrange(fullRange, with: replacement)
        }
        return prettifyOperators(output)
    }

    public static func prettifyOperators(_ s: String) -> String {
        s.replacingOccurrences(of: "*", with: " × ")
            .replacingOccurrences(of: "/", with: " ÷ ")
            .replacingOccurrences(of: "+", with: " + ")
            .replacingOccurrences(of: " - ", with: " − ")
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// True if the formula uses `sum` / `osszesen` / `összesen` as a standalone keyword.
    public static func formulaUsesSum(_ formula: String) -> Bool {
        let pattern = #"(?<![\p{L}\p{N}_])(sum|osszesen|összesen)(?![\p{L}\p{N}_])"#
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return false
        }
        let range = NSRange(formula.startIndex..<formula.endIndex, in: formula)
        return rx.firstMatch(in: formula, range: range) != nil
    }

    /// True if the formula uses `prev` / `elozo` / `előző` as a standalone keyword.
    public static func formulaUsesPrev(_ formula: String) -> Bool {
        let pattern = #"(?<![\p{L}\p{N}_])(prev|elozo|előző)(?![\p{L}\p{N}_])"#
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return false
        }
        let range = NSRange(formula.startIndex..<formula.endIndex, in: formula)
        return rx.firstMatch(in: formula, range: range) != nil
    }

    /// True if a row is a standalone input item (not a subtotal, highlighted summary, or derived reference row).
    public static func isStandaloneItem(_ line: TapeLine) -> Bool {
        if line.isHighlightedResult { return false }
        if line.formula.contains("@{") { return false }
        if formulaUsesSum(line.formula) || formulaUsesPrev(line.formula) { return false }
        return true
    }

    /// Smart insertion index for a newly added item: if the sheet contains a `sum` subtotal row
    /// (even followed by VAT/gross/per-person rows, as in Invoice or Trip Split), standalone items
    /// are inserted immediately before the first matching `sum` row so all downstream totals update.
    public static func insertionIndexForNewItem(in lines: [TapeLine], newLine: TapeLine) -> Int {
        guard isStandaloneItem(newLine) else { return lines.count }
        if let sumIdx = lines.firstIndex(where: { row in
            formulaUsesSum(row.formula) && formatsMatchForSum(row.format, newLine.format)
        }) {
            return sumIdx
        }
        return lines.count
    }

    private static func formatsMatchForSum(_ a: LineFormat, _ b: LineFormat) -> Bool {
        switch (a, b) {
        case (.currency, .currency): return true
        case (.number, .number): return true
        case (.percent, .percent): return true
        default: return false
        }
    }

    /// Evaluates every line in the sheet from top to bottom with cascading Decimal precision.
    public static func evaluate(
        sheet: CalcSheet,
        rates: ExchangeRateTable = .defaultFallback,
        roundingMode: NSDecimalNumber.RoundingMode = .plain
    ) -> [EvaluatedLine] {
        var results: [EvaluatedLine] = []
        var valueByID: [UUID: (value: Decimal, format: LineFormat)] = [:]
        var lastValid: (value: Decimal, format: LineFormat)? = nil

        for line in sheet.lines {
            let targetCurrency = line.format.currencyCode ?? sheet.baseCurrency

            let lookup: (TokenRef) -> Decimal? = { ref in
                switch ref {
                case .lineID(let uuid):
                    guard let entry = valueByID[uuid] else { return nil }
                    return convertIfNeeded(entry.value, from: entry.format, to: line.format, targetCurrency: targetCurrency, rates: rates)
                case .prev:
                    guard let entry = lastValid else { return nil }
                    return convertIfNeeded(entry.value, from: entry.format, to: line.format, targetCurrency: targetCurrency, rates: rates)
                case .vat:
                    return sheet.vatRate
                case .sum:
                    var total = Decimal(0)
                    for prev in results {
                        guard isStandaloneItem(prev.line),
                              formatsMatchForSum(prev.line.format, line.format),
                              let v = prev.rawValue else { continue }
                        total += convertIfNeeded(v, from: prev.line.format, to: line.format, targetCurrency: targetCurrency, rates: rates)
                    }
                    return total
                }
            }

            let eval = evaluateExpression(line.formula, lookup: lookup)
            let scale: Int = {
                switch line.format {
                case .currency(let c): return c.defaultScale
                case .percent: return 1
                case .number: return 2
                }
            }()

            let rounded = eval.value.map { round($0, scale: scale, mode: roundingMode) }
            let evaluated = EvaluatedLine(
                line: line,
                rawValue: eval.value,
                roundedValue: rounded,
                error: eval.error
            )
            results.append(evaluated)

            if let val = eval.value {
                valueByID[line.id] = (val, line.format)
                lastValid = (val, line.format)
            }
        }

        return results
    }

    private static func convertIfNeeded(
        _ value: Decimal,
        from: LineFormat,
        to: LineFormat,
        targetCurrency: CurrencyCode,
        rates: ExchangeRateTable
    ) -> Decimal {
        if case let .currency(src) = from, case let .currency(dst) = to, src != dst {
            return rates.convert(value, from: src, to: dst)
        }
        return value
    }

    // MARK: - Recursive Descent Decimal Parser

    private enum TokenRef {
        case lineID(UUID)
        case prev
        case sum
        case vat
    }

    private enum Token {
        case number(Decimal)
        case op(Character)
        case ref(TokenRef)
    }

    private static func isThousandsSpace(in s: String, at spaceIdx: String.Index) -> Bool {
        guard s[spaceIdx] == " " else { return false }
        var cur = s.index(after: spaceIdx)
        for _ in 0..<3 {
            guard cur < s.endIndex, s[cur].isASCII, s[cur].isNumber else { return false }
            cur = s.index(after: cur)
        }
        if cur < s.endIndex, s[cur].isNumber {
            return false
        }
        return true
    }

    private static func tokenize(_ expr: String) throws -> [Token] {
        let normalized = expr
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: ".")

        var tokens: [Token] = []
        var idx = normalized.startIndex

        while idx < normalized.endIndex {
            let ch = normalized[idx]

            if ch.isWhitespace {
                idx = normalized.index(after: idx)
                continue
            }

            // UUID reference token: @{UUID}
            if ch == "@" {
                let next = normalized.index(after: idx)
                if next < normalized.endIndex, normalized[next] == "{" {
                    if let closeIdx = normalized[next...].firstIndex(of: "}") {
                        let uuidStart = normalized.index(after: next)
                        let uuidStr = String(normalized[uuidStart..<closeIdx])
                        if let uuid = UUID(uuidString: uuidStr) {
                            tokens.append(.ref(.lineID(uuid)))
                            idx = normalized.index(after: closeIdx)
                            continue
                        }
                    }
                }
                throw ParserError.invalidToken("@")
            }

            // Number literal (supports space thousands grouping like "1 200" or "12 500 000.50")
            if ch.isNumber || ch == "." {
                var numStr = ""
                var hasDot = false
                while idx < normalized.endIndex {
                    let c = normalized[idx]
                    if c.isNumber {
                        numStr.append(c)
                        idx = normalized.index(after: idx)
                    } else if c == "." && !hasDot {
                        hasDot = true
                        numStr.append(c)
                        idx = normalized.index(after: idx)
                    } else if c == " " && !hasDot && !numStr.isEmpty && isThousandsSpace(in: normalized, at: idx) {
                        idx = normalized.index(after: idx)
                    } else {
                        break
                    }
                }
                guard let dec = Decimal(string: numStr, locale: Locale(identifier: "en_US_POSIX")) else {
                    throw ParserError.invalidNumber(numStr)
                }
                tokens.append(.number(dec))
                continue
            }

            // Operators
            if "+-*/()%".contains(ch) {
                tokens.append(.op(ch))
                idx = normalized.index(after: idx)
                continue
            }

            // Built-in keywords (prev, sum, vat)
            if ch.isLetter || ch == "_" {
                var ident = ""
                while idx < normalized.endIndex && (normalized[idx].isLetter || normalized[idx].isNumber || normalized[idx] == "_") {
                    ident.append(normalized[idx])
                    idx = normalized.index(after: idx)
                }
                switch ident.lowercased() {
                case "prev", "elozo", "előző":
                    tokens.append(.ref(.prev))
                case "sum", "osszesen", "összesen":
                    tokens.append(.ref(.sum))
                case "vat", "afa", "áfa":
                    tokens.append(.ref(.vat))
                default:
                    throw ParserError.unknownIdentifier(ident)
                }
                continue
            }

            throw ParserError.invalidToken(String(ch))
        }

        return tokens
    }

    private enum ParserError: LocalizedError {
        case invalidToken(String)
        case invalidNumber(String)
        case unknownIdentifier(String)
        case missingReference
        case divisionByZero
        case incomplete

        var errorDescription: String? {
            switch self {
            case .invalidToken(let t): return "Ismeretlen: \(t)"
            case .invalidNumber: return "Hibás szám"
            case .unknownIdentifier(let id): return "Ismeretlen: \(id)"
            case .missingReference: return "Hiányzó hivatkozás"
            case .divisionByZero: return "Nullával osztás"
            case .incomplete: return nil
            }
        }
    }

    private static func evaluateExpression(
        _ expr: String,
        lookup: (TokenRef) -> Decimal?
    ) -> (value: Decimal?, error: String?) {
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return (nil, nil) }

        do {
            let tokens = try tokenize(trimmed)
            if tokens.isEmpty { return (nil, nil) }
            var pos = 0

            func peek() -> Token? {
                pos < tokens.count ? tokens[pos] : nil
            }

            @discardableResult
            func consume() -> Token {
                defer { pos += 1 }
                return tokens[pos]
            }

            func parseAddSub() throws -> Decimal {
                var left = try parseMulDiv()
                while case let .op(op)? = peek(), op == "+" || op == "-" {
                    consume()
                    let (rightVal, isPercent) = try parseMulDivWithPercent()
                    let adjusted = isPercent ? left * (rightVal / Decimal(100)) : rightVal
                    left = op == "+" ? (left + adjusted) : (left - adjusted)
                }
                return left
            }

            func parseMulDivWithPercent() throws -> (Decimal, Bool) {
                var left = try parseUnary()
                if case .op("%")? = peek() {
                    consume()
                    if case let .op(nextOp)? = peek(), nextOp == "*" || nextOp == "/" {
                        left = left / Decimal(100)
                    } else {
                        return (left, true)
                    }
                }
                while case let .op(op)? = peek(), op == "*" || op == "/" {
                    consume()
                    var right = try parseUnary()
                    if case .op("%")? = peek() {
                        consume()
                        right = right / Decimal(100)
                    }
                    if op == "/" {
                        if right == 0 { throw ParserError.divisionByZero }
                        left = left / right
                    } else {
                        left = left * right
                    }
                }
                return (left, false)
            }

            func parseMulDiv() throws -> Decimal {
                var left = try parseUnary()
                if case .op("%")? = peek() {
                    consume()
                    left = left / Decimal(100)
                }
                while case let .op(op)? = peek(), op == "*" || op == "/" {
                    consume()
                    var right = try parseUnary()
                    if case .op("%")? = peek() {
                        consume()
                        right = right / Decimal(100)
                    }
                    if op == "/" {
                        if right == 0 { throw ParserError.divisionByZero }
                        left = left / right
                    } else {
                        left = left * right
                    }
                }
                return left
            }

            func parseUnary() throws -> Decimal {
                if case let .op(op)? = peek(), op == "+" || op == "-" {
                    consume()
                    let val = try parseUnary()
                    return op == "-" ? -val : val
                }
                return try parsePrimary()
            }

            func parsePrimary() throws -> Decimal {
                guard let tok = peek() else { throw ParserError.incomplete }
                switch tok {
                case .number(let n):
                    consume()
                    return n
                case .ref(let ref):
                    consume()
                    guard let val = lookup(ref) else { throw ParserError.missingReference }
                    return val
                case .op("("):
                    consume()
                    let val = try parseAddSub()
                    if case .op(")")? = peek() {
                        consume()
                    }
                    return val
                case .op:
                    throw ParserError.incomplete
                }
            }

            let value = try parseAddSub()
            if peek() != nil {
                return (nil, nil) // mid-typing trailing operator
            }
            if value.isNaN {
                return (nil, "Hiba")
            }
            return (value, nil)
        } catch let err as ParserError {
            return (nil, err.errorDescription)
        } catch {
            return (nil, "Hiba")
        }
    }
}
