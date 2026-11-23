import Foundation

// MARK: - Claude AI: fotóból / szövegből szalagsorok
// Swifthez nincs hivatalos Anthropic SDK → nyers HTTP a Messages API-ra (POST /v1/messages),
// kötött JSON-válasszal (output_config.format = json_schema), így mindig értelmezhető sorok jönnek.
// A számolást NEM az AI végzi: csak képleteket ad, a KALK motorja számol.

public enum AIModel: String, CaseIterable, Identifiable, Codable, Sendable {
    case opus = "claude-opus-5-5"
    case haiku = "claude-haiku-5-5"

    public var id: String { rawValue }

    public func title(_ lang: AppLanguage) -> String {
        switch self {
        case .opus: return lang == .hu ? "Opus 5.5 – pontosabb" : "Opus 5.5 – most accurate"
        case .haiku: return lang == .hu ? "Haiku 5.5 – olcsóbb, gyorsabb" : "Haiku 5.5 – cheaper, faster"
        }
    }
}

public struct AIDraftLine: Identifiable, Hashable, Sendable, Codable {
    public enum Kind: String, Codable, Sendable { case item, total, note }
    public var id = UUID()
    public var label: String
    public var formula: String
    public var kind: Kind
    public var included: Bool = true

    enum CodingKeys: String, CodingKey { case label, formula, kind }

    public init(label: String, formula: String, kind: Kind) {
        self.label = label
        self.formula = formula
        self.kind = kind
    }
}

public struct AIDraft: Sendable, Codable {
    public var title: String
    public var lines: [AIDraftLine]

    public init(title: String, lines: [AIDraftLine]) {
        self.title = title
        self.lines = lines
    }
}

public struct AIAdvice: Sendable, Codable {
    public var reply: String
    public var suggestedLines: [AIDraftLine]

    public init(reply: String, suggestedLines: [AIDraftLine] = []) {
        self.reply = reply
        self.suggestedLines = suggestedLines
    }
}

public enum AIError: LocalizedError, Sendable {
    case missingKey
    case http(Int, String)
    case refused
    case truncated
    case unreadable

    public var errorDescription: String? {
        switch self {
        case .missingKey: return "Nincs megadva Anthropic API-kulcs (Beállítások → AI)."
        case .http(let code, let msg):
            switch code {
            case 401: return "Hibás API-kulcs (401). Ellenőrizd a Beállításokban."
            case 429: return "Túl sok kérés vagy elfogyott a keret (429). Próbáld újra később."
            case 529, 500...599: return "Az Anthropic most túlterhelt (\(code)). Próbáld újra pár perc múlva."
            default: return "Hiba az AI-hívásban (\(code)): \(msg)"
            }
        case .refused: return "Az AI ezt a kérést nem dolgozta fel."
        case .truncated: return "A válasz túl hosszú lett és megszakadt. Próbáld kisebb képpel vagy rövidebb lista."
        case .unreadable: return "Nem sikerült értelmezni a választ."
        }
    }
}

public enum ClaudeAI {
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    /// A válasz JSON-sémája (strict: additionalProperties false + required mindenhol).
    static var schema: [String: Any] { [
        "type": "object",
        "additionalProperties": false,
        "required": ["title", "lines"],
        "properties": [
            "title": ["type": "string"],
            "lines": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["label", "formula", "kind"],
                    "properties": [
                        "label": ["type": "string"],
                        "formula": ["type": "string"],
                        "kind": ["type": "string", "enum": ["item", "total", "note"]],
                    ],
                ],
            ],
        ],
    ] }

    static func systemPrompt(currency: CurrencyCode, vatRate: Decimal, language: AppLanguage) -> String {
        let vat = NSDecimalNumber(decimal: vatRate).stringValue
        return """
        You turn photos of handwritten or printed lists, receipts, delivery notes, and short spoken or typed \
        instructions into rows for KALK, a tape calculator used by small businesses and restaurants in Hungary.

        Output rules:
        - Each row has a short label (the item name, in the language it was written in; keep units like "kg", "l", "db" in the label) \
          and a formula.
        - formula may contain ONLY digits, a decimal point, spaces, + - * / ( ) and %. No units, no currency symbols, no thousands separators, no words, \
          with one exception: the single word sum, which means "the total of all rows above".
        - Hungarian numbers use a decimal comma and space or dot thousands separators: "1.250" or "1 250" means 1250, "2,5" means 2.5. Convert to the plain formula form.
        - For "quantity × unit price" write it as "6 * 890", not the product, so the person can check it.
        - If the source shows a total, add one final row with kind "total" and formula "sum". Do not invent totals that are not asked for or shown.
        - Use kind "note" only for a row that has no number; give it formula "0".
        - Base currency is \(currency.rawValue); VAT rate is \(vat)%. If the instruction asks to add VAT, use a row like "sum * \(vat)%" for the VAT amount; \
          do not compute it yourself.
        - Never guess digits you cannot read: if a number is illegible, use kind "note", formula "0", and put "?" in the label.
        - title: a short name for the sheet (2-4 words) in \(language == .hu ? "Hungarian" : "English").
        """
    }

    /// Fotó (JPEG) és/vagy szöveges utasítás → szalagsor-tervezet.
    public static func draft(
        apiKey: String,
        model: AIModel,
        imageJPEG: Data?,
        instruction: String?,
        currency: CurrencyCode,
        vatRate: Decimal,
        language: AppLanguage
    ) async throws -> AIDraft {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.missingKey }

        var content: [[String: Any]] = []
        if let imageJPEG {
            content.append([
                "type": "image",
                "source": ["type": "base64", "media_type": "image/jpeg", "data": imageJPEG.base64EncodedString()],
            ])
        }
        let ask = instruction?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        content.append([
            "type": "text",
            "text": ask.isEmpty ? "Read every item on this image and turn it into rows." : ask,
        ])

        var body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 8000,
            "system": systemPrompt(currency: currency, vatRate: vatRate, language: language),
            "messages": [["role": "user", "content": content]],
            "output_config": [
                "effort": model == .opus ? "medium" : "low",
                "format": ["type": "json_schema", "schema": schema],
            ],
        ]
        var betas: [String] = []
        if model == .opus {
            // szerveroldali tartalékmodell elutasítás esetére
            body["fallbacks"] = "default"
            betas.append("server-side-fallback-2026-07-01")
        }

        var req = URLRequest(url: endpoint, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if !betas.isEmpty { req.setValue(betas.joined(separator: ","), forHTTPHeaderField: "anthropic-beta") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String } ?? ""
            throw AIError.http(status, msg)
        }
        return try parse(data)
    }

    /// A Messages API válaszának feldolgozása (külön, hogy tesztelhető legyen).
    static func parse(_ data: Data) throws -> AIDraft {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AIError.unreadable }
        let stop = json["stop_reason"] as? String
        if stop == "refusal" { throw AIError.refused }
        if stop == "max_tokens" { throw AIError.truncated }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard let textData = text.data(using: .utf8),
              var draft = try? JSONDecoder().decode(AIDraft.self, from: textData) else { throw AIError.unreadable }
        draft.lines = draft.lines.map(sanitize)
        return draft
    }

    /// Biztonsági háló: csak megengedett karakterek; „sum” megtartva.
    static func sanitize(_ line: AIDraftLine) -> AIDraftLine {
        var l = line
        let f = l.formula.trimmingCharacters(in: .whitespaces)
        if f.lowercased() == "sum" { l.formula = "sum"; return l }
        let allowed = Set("0123456789.+-*/()%")  // szóköz is ki: „4 200” → 4200
        let cleaned = f.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: ",", with: ".").filter { allowed.contains($0) }
        l.formula = cleaned.isEmpty ? "0" : cleaned
        if cleaned.isEmpty && l.kind != .note { l.kind = .note }
        return l
    }

    /// Tervezet → valódi szalagsorok (a kiemelt összesítő a „total” sor).
    public static func tapeLines(from draft: AIDraft, currency: CurrencyCode) -> [TapeLine] {
        draft.lines.filter { $0.included }.map { d in
            TapeLine(label: d.label, formula: d.formula,
                     format: .currency(currency),
                     isHighlightedResult: d.kind == .total)
        }
    }

    static var adviceSchema: [String: Any] { [
        "type": "object",
        "additionalProperties": false,
        "required": ["reply", "suggestedLines"],
        "properties": [
            "reply": ["type": "string"],
            "suggestedLines": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["label", "formula", "kind"],
                    "properties": [
                        "label": ["type": "string"],
                        "formula": ["type": "string"],
                        "kind": ["type": "string", "enum": ["item", "total", "note"]],
                    ],
                ],
            ],
        ],
    ] }

    /// Kontextus-érzékeny AI tanácsadás és közvetlen sor-javaslat az aktuális lap alapján.
    public static func advise(
        apiKey: String,
        model: AIModel,
        question: String,
        sheet: CalcSheet,
        evaluated: [EvaluatedLine],
        language: AppLanguage
    ) async throws -> AIAdvice {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.missingKey }

        let contextText = Formatting.exportPlainText(sheet: sheet, evaluated: evaluated, language: language)
        let vatStr = NSDecimalNumber(decimal: sheet.vatRate).stringValue
        let system = """
        You are KALK's built-in business & pricing assistant inside an iOS/macOS tape calculator.
        You see the user's current live sheet and numbers.
        Respond in \(language == .hu ? "concise, practical Hungarian" : "concise, practical English").
        Rules:
        - Give direct, sharp, actionable advice (2-5 short sentences max) in `reply`.
        - Never call contribution margin "profit"; distinguish net revenue, variable costs, and margin.
        - If the user asks to add items, test a discount, or model a scenario, include clean KALK rows in `suggestedLines` \
          using ONLY digits, decimal point, + - * / ( ) % or `sum`. Otherwise return an empty `suggestedLines` array.
        - Base currency: \(sheet.baseCurrency.rawValue), active VAT: \(vatStr)%.
        """

        let userPrompt = """
        Current sheet:
        \(contextText)

        User question / request:
        \(question)
        """

        var body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 2000,
            "system": system,
            "messages": [["role": "user", "content": [["type": "text", "text": userPrompt]]]],
            "output_config": [
                "effort": "low",
                "format": ["type": "json_schema", "schema": adviceSchema],
            ],
        ]
        var betas: [String] = []
        if model == .opus {
            body["fallbacks"] = "default"
            betas.append("server-side-fallback-2026-07-01")
        }

        var req = URLRequest(url: endpoint, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if !betas.isEmpty { req.setValue(betas.joined(separator: ","), forHTTPHeaderField: "anthropic-beta") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String } ?? ""
            throw AIError.http(status, msg)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw AIError.unreadable }
        let stop = json["stop_reason"] as? String
        if stop == "refusal" { throw AIError.refused }
        if stop == "max_tokens" { throw AIError.truncated }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard let textData = text.data(using: .utf8),
              var advice = try? JSONDecoder().decode(AIAdvice.self, from: textData) else { throw AIError.unreadable }
        advice.suggestedLines = advice.suggestedLines.map(sanitize)
        return advice
    }
}
