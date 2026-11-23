import Foundation

/// Local JSON persistence & Undo/Redo stack for KALK sheets.
/// Updates existing sheets in-place instead of spawning history duplicates on every edit.
public final class SheetRepository {
    private let fileURL: URL
    private let tombstonesURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(directoryURL: URL? = nil) {
        let dir = KalkSharedContainer.resolvedDirectoryURL(override: directoryURL)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("sheets.json")
        self.tombstonesURL = dir.appendingPathComponent("deleted-sheets.json")

        // One-time migration from legacy Application Support path if App Group container is new
        if directoryURL == nil, !FileManager.default.fileExists(atPath: self.fileURL.path) {
            let legacy = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                .appendingPathComponent("KALK/sheets.json")
            if legacy != self.fileURL, FileManager.default.fileExists(atPath: legacy.path) {
                try? FileManager.default.copyItem(at: legacy, to: self.fileURL)
            }
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func loadDeletedIDs() -> [UUID: Date] {
        guard let data = try? Data(contentsOf: tombstonesURL),
              let decoded = try? decoder.decode([UUID: Date].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public func saveDeletedIDs(_ ids: [UUID: Date]) {
        guard let data = try? encoder.encode(ids) else { return }
        try? data.write(to: tombstonesURL, options: .atomic)
    }

    public func loadSheets(defaultLanguage: AppLanguage = .hu) -> [CalcSheet] {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode([CalcSheet].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        let currency: CurrencyCode = defaultLanguage == .hu ? .HUF : .EUR
        let vat: Decimal = defaultLanguage == .hu ? 27 : 20
        return [
            SheetTemplate.webshopPricing.makeSheet(currency: currency, vatRate: vat, language: defaultLanguage),
            SheetTemplate.restaurantFoodCost.makeSheet(
                currency: currency,
                vatRate: defaultLanguage == .hu ? 5 : vat,
                language: defaultLanguage
            ),
        ]
    }

    public func saveSheets(_ sheets: [CalcSheet]) {
        guard let data = try? encoder.encode(sheets) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    /// Duplicates a sheet cleanly, regenerating line UUIDs AND remapping all `@{UUID}` references
    /// so the duplicate is 100% independent of the original sheet.
    public static func duplicate(_ sheet: CalcSheet, newTitle: String) -> CalcSheet {
        var idMap: [UUID: UUID] = [:]
        for line in sheet.lines {
            idMap[line.id] = UUID()
        }

        let remappedLines = sheet.lines.map { line -> TapeLine in
            var newFormula = line.formula
            for (oldID, newID) in idMap {
                newFormula = newFormula.replacingOccurrences(
                    of: DecimalEngine.token(for: oldID),
                    with: DecimalEngine.token(for: newID)
                )
            }
            return TapeLine(
                id: idMap[line.id]!,
                label: line.label,
                formula: newFormula,
                format: line.format,
                fxStamp: line.fxStamp,
                isHighlightedResult: line.isHighlightedResult
            )
        }

        let now = Date()
        return CalcSheet(
            id: UUID(),
            title: newTitle,
            baseCurrency: sheet.baseCurrency,
            vatRate: sheet.vatRate,
            lines: remappedLines,
            createdAt: now,
            updatedAt: now
        )
    }
}

/// Lightweight immutable snapshot Undo/Redo manager for a single sheet's lines.
public struct SheetUndoStack: Sendable {
    private var undoHistory: [[TapeLine]] = []
    private var redoHistory: [[TapeLine]] = []
    private let maxDepth: Int

    public init(maxDepth: Int = 50) {
        self.maxDepth = maxDepth
    }

    public var canUndo: Bool { !undoHistory.isEmpty }
    public var canRedo: Bool { !redoHistory.isEmpty }

    public mutating func recordSnapshot(_ lines: [TapeLine]) {
        if undoHistory.last == lines { return }
        undoHistory.append(lines)
        if undoHistory.count > maxDepth {
            undoHistory.removeFirst()
        }
        redoHistory.removeAll()
    }

    public mutating func undo(current: [TapeLine]) -> [TapeLine]? {
        guard let previous = undoHistory.popLast() else { return nil }
        redoHistory.append(current)
        return previous
    }

    public mutating func redo(current: [TapeLine]) -> [TapeLine]? {
        guard let next = redoHistory.popLast() else { return nil }
        undoHistory.append(current)
        return next
    }

    public mutating func reset() {
        undoHistory.removeAll()
        redoHistory.removeAll()
    }
}
