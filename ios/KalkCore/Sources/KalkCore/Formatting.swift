import Foundation

public enum Formatting {
    public static func formatDecimal(
        _ value: Decimal,
        scale: Int,
        decimalSeparator: String = ","
    ) -> String {
        let rounded = DecimalEngine.round(value, scale: scale)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "\u{202F}"
        formatter.decimalSeparator = decimalSeparator
        formatter.minimumFractionDigits = scale == 0 ? 0 : 0
        formatter.maximumFractionDigits = scale
        return formatter.string(from: NSDecimalNumber(decimal: rounded)) ?? "0"
    }

    public static func formatCurrency(
        _ value: Decimal,
        currency: CurrencyCode,
        decimalSeparator: String = ","
    ) -> String {
        let scale = currency.defaultScale
        let rounded = DecimalEngine.round(value, scale: scale)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "\u{202F}"
        formatter.decimalSeparator = decimalSeparator
        formatter.minimumFractionDigits = scale
        formatter.maximumFractionDigits = scale
        let num = formatter.string(from: NSDecimalNumber(decimal: rounded)) ?? "0"
        return currency.isSuffix ? "\(num) \(currency.symbol)" : "\(currency.symbol)\(num)"
    }

    public static func formatLineValue(
        _ evaluated: EvaluatedLine,
        language: AppLanguage = .hu
    ) -> String {
        let sep = language == .hu ? "," : "."
        guard let val = evaluated.roundedValue else {
            return evaluated.error ?? "—"
        }
        switch evaluated.line.format {
        case .currency(let code):
            return formatCurrency(val, currency: code, decimalSeparator: sep)
        case .percent:
            return "\(formatDecimal(val, scale: 1, decimalSeparator: sep))%"
        case .number:
            return formatDecimal(val, scale: 2, decimalSeparator: sep)
        }
    }

    /// Clean plain-text export for ShareLink / clipboard (Notes, Messages, Email).
    public static func exportPlainText(
        sheet: CalcSheet,
        evaluated: [EvaluatedLine],
        language: AppLanguage = .hu
    ) -> String {
        let vatText = language == .hu
            ? "ÁFA: \(formatDecimal(sheet.vatRate, scale: 1))%"
            : "VAT: \(formatDecimal(sheet.vatRate, scale: 1, decimalSeparator: "."))%"
        var out: [String] = [
            "\(sheet.title) (\(vatText))",
            String(repeating: "—", count: 28)
        ]
        for (idx, item) in evaluated.enumerated() {
            let name = item.line.label.isEmpty ? String(format: "%02d.", idx + 1) : item.line.label
            let val = formatLineValue(item, language: language)
            if let stamp = item.line.fxStamp {
                let srcTag = stamp.source == .ecbReference ? "EKB" : "Manual"
                out.append("\(name): \(val) [\(srcTag) \(stamp.rateDate)]")
            } else {
                out.append("\(name): \(val)")
            }
        }
        return out.joined(separator: "\n")
    }
}
