import Foundation

public enum KalkSharedContainer {
    public static let appGroupID = "group.eu.kalkapp.kalk"
    public static let iCloudKVSKey = "kalk.cloud.payload.v1"

    public static func resolvedDirectoryURL(override: URL? = nil) -> URL {
        if let override { return override }
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return groupURL.appendingPathComponent("KALK", isDirectory: true)
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("KALK", isDirectory: true)
    }
}

// MARK: - Widget Snapshot (shared between Main App, AppIntents & WidgetKit)

public struct WidgetRowPreview: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let label: String
    public let value: String
    public let isHighlighted: Bool

    public init(id: UUID, label: String, value: String, isHighlighted: Bool) {
        self.id = id
        self.label = label
        self.value = value
        self.isHighlighted = isHighlighted
    }
}

public struct WidgetSheetSnapshot: Codable, Hashable, Sendable {
    public let sheetID: UUID
    public let title: String
    public let mainLabel: String
    public let mainValue: String
    public let rowCount: Int
    public let vatRateText: String
    public let topRows: [WidgetRowPreview]
    public let eurHufRate: String
    public let rateDate: String
    public let updatedAt: Date

    public init(
        sheetID: UUID,
        title: String,
        mainLabel: String,
        mainValue: String,
        rowCount: Int,
        vatRateText: String,
        topRows: [WidgetRowPreview],
        eurHufRate: String,
        rateDate: String,
        updatedAt: Date
    ) {
        self.sheetID = sheetID
        self.title = title
        self.mainLabel = mainLabel
        self.mainValue = mainValue
        self.rowCount = rowCount
        self.vatRateText = vatRateText
        self.topRows = topRows
        self.eurHufRate = eurHufRate
        self.rateDate = rateDate
        self.updatedAt = updatedAt
    }

    public static let placeholder = WidgetSheetSnapshot(
        sheetID: UUID(),
        title: "Webshop árazás",
        mainLabel: "Eladásonkénti fedezet",
        mainValue: "6 620 Ft",
        rowCount: 9,
        vatRateText: "ÁFA 27%",
        topRows: [
            WidgetRowPreview(id: UUID(), label: "Bruttó eladási ár", value: "19 990 Ft", isHighlighted: false),
            WidgetRowPreview(id: UUID(), label: "Nettó árbevétel", value: "15 740 Ft", isHighlighted: false),
            WidgetRowPreview(id: UUID(), label: "Fedezeti arány", value: "42,1%", isHighlighted: true),
        ],
        eurHufRate: "405,00 Ft",
        rateDate: "2026-11-20",
        updatedAt: Date()
    )
}

public enum WidgetSnapshotStore {
    private static let fileName = "widget-snapshot.json"

    public static func build(
        sheet: CalcSheet,
        rates: ExchangeRateTable,
        language: AppLanguage
    ) -> WidgetSheetSnapshot {
        let evaluated = DecimalEngine.evaluate(sheet: sheet, rates: rates)
        let sep = language == .hu ? "," : "."
        let keyRow = evaluated.last(where: { $0.line.isHighlightedResult && $0.roundedValue != nil })
            ?? evaluated.last(where: { $0.roundedValue != nil })

        let mainLabel = keyRow?.line.label.isEmpty == false
            ? keyRow!.line.label
            : (language == .hu ? "Összesen" : "Total")
        let mainValue = keyRow.map { Formatting.formatLineValue($0, language: language) }
            ?? Formatting.formatCurrency(0, currency: sheet.baseCurrency, decimalSeparator: sep)

        let vatNum = Formatting.formatDecimal(sheet.vatRate, scale: 1, decimalSeparator: sep)
        let vatText = language == .hu ? "ÁFA \(vatNum)%" : "VAT \(vatNum)%"

        let previewRows: [WidgetRowPreview] = evaluated
            .filter { $0.roundedValue != nil && $0.id != keyRow?.id }
            .prefix(3)
            .map { item in
                let lbl = item.line.label.isEmpty
                    ? DecimalEngine.displayFormula(item.line.formula, lines: sheet.lines)
                    : item.line.label
                return WidgetRowPreview(
                    id: item.id,
                    label: lbl,
                    value: Formatting.formatLineValue(item, language: language),
                    isHighlighted: item.line.isHighlightedResult
                )
            }

        let eurHuf = Formatting.formatCurrency(rates.rate(from: .EUR, to: .HUF), currency: .HUF, decimalSeparator: sep)

        return WidgetSheetSnapshot(
            sheetID: sheet.id,
            title: sheet.title,
            mainLabel: mainLabel,
            mainValue: mainValue,
            rowCount: sheet.lines.count,
            vatRateText: vatText,
            topRows: previewRows,
            eurHufRate: eurHuf,
            rateDate: rates.publicationDate,
            updatedAt: Date()
        )
    }

    public static func save(_ snapshot: WidgetSheetSnapshot, directoryURL: URL? = nil) {
        let dir = KalkSharedContainer.resolvedDirectoryURL(override: directoryURL)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(fileName)
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        if let data = try? enc.encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public static func load(directoryURL: URL? = nil) -> WidgetSheetSnapshot? {
        let dir = KalkSharedContainer.resolvedDirectoryURL(override: directoryURL)
        let url = dir.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(WidgetSheetSnapshot.self, from: data)
    }
}

// MARK: - iCloud KVS Two-Way Sync & Deterministic Conflict Merger

public struct CloudSheetPayload: Codable, Hashable, Sendable {
    public let sheets: [CalcSheet]
    public let deletedIDs: [UUID: Date]
    public let syncedAt: Date

    public init(sheets: [CalcSheet], deletedIDs: [UUID: Date], syncedAt: Date = Date()) {
        self.sheets = sheets
        self.deletedIDs = deletedIDs
        self.syncedAt = syncedAt
    }
}

public enum SheetSyncMerger {
    /// Deterministic last-write-wins merge with deletion tombstones.
    /// Newer `updatedAt` wins on concurrent edits; deletion wins if `deletedAt >= sheet.updatedAt`.
    public static func merge(
        localSheets: [CalcSheet],
        localDeleted: [UUID: Date],
        remoteSheets: [CalcSheet],
        remoteDeleted: [UUID: Date],
        now: Date = Date()
    ) -> (sheets: [CalcSheet], deletedIDs: [UUID: Date]) {
        // Combine tombstones, keeping the latest deletion date and pruning entries older than 90 days
        let cutoff = now.addingTimeInterval(-90 * 24 * 3600)
        var mergedDeleted: [UUID: Date] = [:]
        for (id, date) in localDeleted where date >= cutoff {
            mergedDeleted[id] = date
        }
        for (id, date) in remoteDeleted where date >= cutoff {
            if let existing = mergedDeleted[id] {
                if date > existing { mergedDeleted[id] = date }
            } else {
                mergedDeleted[id] = date
            }
        }

        var byID: [UUID: CalcSheet] = [:]
        for sheet in localSheets {
            byID[sheet.id] = sheet
        }
        for remote in remoteSheets {
            if let existing = byID[remote.id] {
                if remote.updatedAt > existing.updatedAt {
                    byID[remote.id] = remote
                }
            } else {
                byID[remote.id] = remote
            }
        }

        // Remove sheets whose tombstone is newer than or equal to the sheet's updatedAt
        var finalSheets: [CalcSheet] = []
        for (id, sheet) in byID {
            if let deletedAt = mergedDeleted[id], deletedAt >= sheet.updatedAt {
                continue
            }
            finalSheets.append(sheet)
        }

        finalSheets.sort { $0.updatedAt > $1.updatedAt }
        return (finalSheets, mergedDeleted)
    }
}

public final class CloudSyncCoordinator: @unchecked Sendable {
    private let store: NSUbiquitousKeyValueStore
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(store: NSUbiquitousKeyValueStore = .default) {
        self.store = store
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    @discardableResult
    public func push(sheets: [CalcSheet], deletedIDs: [UUID: Date]) -> Bool {
        let payload = CloudSheetPayload(sheets: sheets, deletedIDs: deletedIDs, syncedAt: Date())
        guard let data = try? encoder.encode(payload) else { return false }
        // NSUbiquitousKeyValueStore has a 1 MB per-key limit; guard safely
        guard data.count < 950_000 else { return false }
        store.set(data, forKey: KalkSharedContainer.iCloudKVSKey)
        return store.synchronize()
    }

    public func pull() -> CloudSheetPayload? {
        _ = store.synchronize()
        guard let data = store.data(forKey: KalkSharedContainer.iCloudKVSKey) else { return nil }
        return try? decoder.decode(CloudSheetPayload.self, from: data)
    }
}
