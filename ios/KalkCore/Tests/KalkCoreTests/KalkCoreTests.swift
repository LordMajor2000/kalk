import XCTest
@testable import KalkCore

final class KalkCoreTests: XCTestCase {
    func testDecimalPrecisionNoFloatingDrift() {
        let sheet = CalcSheet(
            title: "Precision",
            baseCurrency: .EUR,
            vatRate: 20,
            lines: [
                TapeLine(label: "A", formula: "0.1 + 0.2", format: .currency(.EUR))
            ]
        )
        let eval = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(eval[0].roundedValue, Decimal(string: "0.30")!)
    }

    func testWebshopPricingAndAkciosArDuplicationFlow() {
        var sheet = SheetTemplate.webshopPricing.makeSheet(currency: .HUF, vatRate: 27, language: .hu)
        let initialEval = DecimalEngine.evaluate(sheet: sheet)

        // Row 0: Gross 19 990 Ft
        // Row 1: Net = 19990 / 1.27 = 15 740.157... -> 15 740 Ft
        // Row 2: VAT = 19990 - 15740.157 = 4 249.84... -> 4 250 Ft
        // Row 7: Contribution margin = 15740.157 - 6800 - 450 - 1490 - (19990 * 0.019 = 379.81) = 6620.347... -> 6 620 Ft
        XCTAssertEqual(initialEval[0].roundedValue, Decimal(19990))
        XCTAssertEqual(initialEval[1].roundedValue, Decimal(15740))
        XCTAssertEqual(initialEval[2].roundedValue, Decimal(4250))
        XCTAssertEqual(initialEval[7].roundedValue, Decimal(6620))
        XCTAssertEqual(initialEval[8].roundedValue, Decimal(string: "42.1")!)

        // Duplicate as "Akciós ár" and lower gross price to 14 990 Ft
        var promo = SheetRepository.duplicate(sheet, newTitle: "Akciós ár")
        promo.lines[0].formula = "14990"
        let promoEval = DecimalEngine.evaluate(sheet: promo)

        // Original sheet must stay untouched
        let originalCheck = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(originalCheck[0].roundedValue, Decimal(19990))
        XCTAssertEqual(originalCheck[7].roundedValue, Decimal(6620))

        // Promo sheet recalculates cleanly:
        // Net = 14990 / 1.27 = 11803.1496...
        // Payment fee = 14990 * 0.019 = 284.81
        // Margin = 11803.1496 - 6800 - 450 - 1490 - 284.81 = 2778.3396 -> 2778 Ft
        XCTAssertEqual(promoEval[1].roundedValue, Decimal(11803))
        XCTAssertEqual(promoEval[7].roundedValue, Decimal(2778))
        XCTAssertEqual(promoEval[8].roundedValue, Decimal(string: "23.5")!)

        // Rename "Nettó beszerzés" -> "Nagyker beszerzés" must NOT break any downstream formula!
        sheet.lines[3].label = "Nagyker beszerzés"
        let afterRename = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(afterRename[7].roundedValue, Decimal(6620))
        let display = DecimalEngine.displayFormula(sheet.lines[7].formula, lines: sheet.lines)
        XCTAssertTrue(display.contains("Nagyker beszerzés"))
    }

    func testRestaurantFoodCostTemplate() {
        var sheet = SheetTemplate.restaurantFoodCost.makeSheet(currency: .HUF, vatRate: 5, language: .hu)
        let eval = DecimalEngine.evaluate(sheet: sheet)

        // Recipe = 6400, Portions = 4 -> 1600 / portion
        // Menu gross = 4990, VAT 5% -> Net = 4990 / 1.05 = 4752.38... -> 4752 Ft
        // Food cost ratio = 1600 / 4752.38 * 100 = 33.667% -> 33.7%
        // Remaining = 4752.38 - 1600 = 3152.38 -> 3152 Ft
        XCTAssertEqual(eval[2].roundedValue, Decimal(1600))
        XCTAssertEqual(eval[4].roundedValue, Decimal(4752))
        XCTAssertEqual(eval[5].roundedValue, Decimal(string: "33.7")!)
        XCTAssertEqual(eval[6].roundedValue, Decimal(3152))

        // Change portions to 5 -> cost/portion drops to 1280 Ft
        sheet.lines[1].formula = "5"
        let updated = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(updated[2].roundedValue, Decimal(1280))
        XCTAssertEqual(updated[6].roundedValue, Decimal(3472))
    }

    func testFXQuoteWithManualRateAndFrozenStamp() {
        let rates = ExchangeRateTable.defaultFallback // 1 EUR = 405 HUF, date 2026-11-20
        let quote = FXEngine.calculate(
            amount: Decimal(1000),
            from: .EUR,
            to: .HUF,
            rateTable: rates,
            manualRate: Decimal(410),
            feeMode: .percent(Decimal(1))
        )

        // 1% fee on 1000 EUR = 10 EUR -> 990 EUR * 410 = 405 900 Ft
        XCTAssertEqual(quote.feeInSource, Decimal(10))
        XCTAssertEqual(quote.netTargetAmount, Decimal(405900))
        XCTAssertEqual(quote.source, .manual)

        let frozenLine = FXEngine.makeFrozenTapeLine(from: quote, label: "Beszerzés EUR")
        let sheet = CalcSheet(title: "Import", baseCurrency: .HUF, vatRate: 27, lines: [frozenLine])

        // Even if ECB rates change drastically tomorrow, the frozen line value MUST NOT change!
        let tomorrowRates = ExchangeRateTable(
            perEUR: [.EUR: 1, .HUF: Decimal(450)],
            publicationDate: "2026-11-27"
        )
        let evalTomorrow = DecimalEngine.evaluate(sheet: sheet, rates: tomorrowRates)
        XCTAssertEqual(evalTomorrow[0].roundedValue, Decimal(405900))
        XCTAssertEqual(evalTomorrow[0].line.fxStamp?.rateDate, "2026-11-20")
    }

    func testFXChartSummaryStatsAndRangePosition() {
        let pts = [
            FXHistoryPoint(dateString: "2026-11-10", rate: Decimal(400)),
            FXHistoryPoint(dateString: "2026-11-15", rate: Decimal(410)),
            FXHistoryPoint(dateString: "2026-11-20", rate: Decimal(405)),
        ]
        let summary = FXChartSummary.build(from: pts)
        XCTAssertNotNil(summary)
        XCTAssertEqual(summary?.minRate, Decimal(400))
        XCTAssertEqual(summary?.maxRate, Decimal(410))
        XCTAssertEqual(summary?.avgRate, Decimal(405))
        XCTAssertEqual(summary?.changePercent, Decimal(string: "1.25")!)
        XCTAssertEqual(summary?.isPositive, true)
        XCTAssertEqual(summary?.rangePosition ?? 0, 0.5, accuracy: 0.001)
    }

    func testUndoRedoStack() {
        var stack = SheetUndoStack()
        let v1 = [TapeLine(label: "Ár", formula: "1000")]
        let v2 = [TapeLine(label: "Ár", formula: "2000")]

        stack.recordSnapshot(v1)
        XCTAssertTrue(stack.canUndo)
        XCTAssertFalse(stack.canRedo)

        let undone = stack.undo(current: v2)
        XCTAssertEqual(undone, v1)
        XCTAssertTrue(stack.canRedo)

        let redone = stack.redo(current: v1)
        XCTAssertEqual(redone, v2)
    }
}

final class TemplateCatalogTests: XCTestCase {
    func testEveryTemplateEvaluatesWithoutErrors() {
        for tpl in SheetTemplate.allCases {
            for cur in [CurrencyCode.HUF, .EUR] {
                let vat = tpl.suggestedVAT(currency: cur, fallback: 20)
                let sheet = tpl.makeSheet(currency: cur, vatRate: vat, language: .hu)
                let eval = DecimalEngine.evaluate(sheet: sheet)
                for e in eval {
                    XCTAssertNil(e.error, "\(tpl) \(cur) – \(e.line.label): \(e.error ?? "")")
                    XCTAssertNotNil(e.roundedValue, "\(tpl) \(cur) – \(e.line.label)")
                }
            }
        }
    }

    func testMenuPricingMath() {
        let sheet = SheetTemplate.menuPricing.makeSheet(currency: .HUF, vatRate: 5, language: .hu)
        let e = DecimalEngine.evaluate(sheet: sheet)
        // 1350 / 0.30 = 4500 nettó → ×1,05 = 4725 bruttó
        XCTAssertEqual(e[2].roundedValue, Decimal(4500))
        XCTAssertEqual(e[3].roundedValue, Decimal(4725))
    }

    func testInventorySumAndDailyClose() {
        let inv = DecimalEngine.evaluate(sheet: SheetTemplate.inventory.makeSheet(currency: .HUF, vatRate: 27, language: .hu))
        // 8000 + 7020 + 23340 + 23600 = 61960
        XCTAssertEqual(inv.last?.roundedValue, Decimal(61960))
        let close = DecimalEngine.evaluate(sheet: SheetTemplate.dailyClose.makeSheet(currency: .HUF, vatRate: 5, language: .hu))
        // (186400-30000) + 412900 + 58000 = 627300
        XCTAssertEqual(close[5].roundedValue, Decimal(627300))
    }

    func testQuickEntryParsing() {
        XCTAssertEqual(QuickEntry.parse("liszt 12x450")?.label, "liszt")
        XCTAssertEqual(QuickEntry.parse("liszt 12x450")?.formula, "12 * 450")
        XCTAssertEqual(QuickEntry.parse("Olívaolaj 1l 6 × 3890")?.label, "Olívaolaj 1l")
        XCTAssertEqual(QuickEntry.parse("Olívaolaj 1l 6 × 3890")?.formula, "6 * 3890")
        XCTAssertEqual(QuickEntry.parse("2500+800")?.label, "")
        XCTAssertNil(QuickEntry.parse("csak szöveg"))
    }
}

final class RevolutAndExportTests: XCTestCase {
    private func ny(_ s: String) -> Date {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        f.timeZone = TimeZone(identifier: "America/New_York")
        return f.date(from: s)!
    }

    func testWeekendWindowNewYorkTime() {
        // 2026-11-27 péntek
        XCTAssertFalse(RevolutPlan.isWeekendWindow(ny("2026-11-27 16:59")))
        XCTAssertTrue(RevolutPlan.isWeekendWindow(ny("2026-11-27 17:00")))
        XCTAssertTrue(RevolutPlan.isWeekendWindow(ny("2026-11-28 12:00")))
        XCTAssertTrue(RevolutPlan.isWeekendWindow(ny("2026-11-29 17:59")))
        XCTAssertFalse(RevolutPlan.isWeekendWindow(ny("2026-11-29 18:00")))
    }

    func testStandardOverLimitOnlyOnExcess() {
        // 1000 EUR ≈ 373 550 Ft, Standard limit 350 000, már 0 felhasználva → 23 550 Ft felett 1%
        let f = RevolutEstimator.fees(plan: .standard, amount: 1000, amountInHUF: 373_550, usedThisMonthHUF: 0, at: ny("2026-11-25 10:00"))
        XCTAssertFalse(f.isWeekend)
        XCTAssertEqual(f.excessHUF, 23_550)
        XCTAssertEqual(DecimalEngine.round(f.overLimitFee, scale: 2), Decimal(string: "0.63")!)
        XCTAssertEqual(f.weekendFee, 0)
    }

    func testPlusWeekendFee() {
        let f = RevolutEstimator.fees(plan: .plus, amount: 200, amountInHUF: 74_710, usedThisMonthHUF: 0, at: ny("2026-11-28 10:00"))
        XCTAssertEqual(f.weekendFee, 1) // 0,5% × 200
        XCTAssertEqual(f.overLimitFee, 0)
    }

    func testCSVExportHungarian() {
        let sheet = SheetTemplate.inventory.makeSheet(currency: .HUF, vatRate: 27, language: .hu)
        let csv = SheetExport.csv(sheet, evaluated: DecimalEngine.evaluate(sheet: sheet), language: .hu)
        XCTAssertTrue(csv.contains("1;Liszt (kg);25 × 320;8000;HUF"))
        XCTAssertTrue(csv.contains("Készletérték (nettó);sum;61960;HUF"))
    }
}

final class ClaudeAITests: XCTestCase {
    private func response(_ inner: String, stop: String = "end_turn") -> Data {
        let escaped = inner.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return #"{"content":[{"type":"text","text":"\#(escaped)"}],"stop_reason":"\#(stop)"}"#.data(using: .utf8)!
    }

    func testParseAndSanitize() throws {
        let inner = #"{"title":"Heti leltár","lines":[{"label":"Liszt (kg)","formula":"25 × 320","kind":"item"},{"label":"Sajt","formula":"2,5*4 200 Ft","kind":"item"},{"label":"Összesen","formula":"sum","kind":"total"}]}"#
        let draft = try ClaudeAI.parse(response(inner))
        XCTAssertEqual(draft.title, "Heti leltár")
        XCTAssertEqual(draft.lines[0].formula, "25*320")
        XCTAssertEqual(draft.lines[1].formula, "2.5*4200")
        XCTAssertEqual(draft.lines[2].formula, "sum")
        let lines = ClaudeAI.tapeLines(from: draft, currency: .HUF)
        let sheet = CalcSheet(title: draft.title, lines: lines)
        let eval = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(eval[0].roundedValue, 8000)
        XCTAssertEqual(eval[2].roundedValue, 8000 + 10500)
        XCTAssertTrue(lines[2].isHighlightedResult)
    }

    func testRefusalAndTruncation() {
        XCTAssertThrowsError(try ClaudeAI.parse(response("{}", stop: "refusal")))
        XCTAssertThrowsError(try ClaudeAI.parse(response("{\"title\":", stop: "max_tokens")))
    }

    func testCloudSyncMergeNewerWinsAndTombstonesDelete() {
        let now = Date()
        let older = now.addingTimeInterval(-300)
        let newer = now.addingTimeInterval(-60)

        let sharedID = UUID()
        let deletedID = UUID()
        let remoteOnlyID = UUID()

        let localOld = CalcSheet(id: sharedID, title: "Régi cím", updatedAt: older)
        let localToBeDeleted = CalcSheet(id: deletedID, title: "Törlendő", updatedAt: older)

        let remoteNew = CalcSheet(id: sharedID, title: "Frissített Mac-en", updatedAt: newer)
        let remoteOnly = CalcSheet(id: remoteOnlyID, title: "iPhone-on készült", updatedAt: newer)

        let merged = SheetSyncMerger.merge(
            localSheets: [localOld, localToBeDeleted],
            localDeleted: [:],
            remoteSheets: [remoteNew, remoteOnly],
            remoteDeleted: [deletedID: newer],
            now: now
        )

        XCTAssertEqual(merged.sheets.count, 2)
        XCTAssertEqual(merged.sheets.first(where: { $0.id == sharedID })?.title, "Frissített Mac-en")
        XCTAssertNotNil(merged.sheets.first(where: { $0.id == remoteOnlyID }))
        XCTAssertNil(merged.sheets.first(where: { $0.id == deletedID }))
        XCTAssertEqual(merged.deletedIDs[deletedID], newer)
    }

    func testWidgetSnapshotBuildAndRoundTrip() throws {
        let sheet = SheetTemplate.webshopPricing.makeSheet(currency: .HUF, vatRate: 27, language: .hu)
        let snap = WidgetSnapshotStore.build(sheet: sheet, rates: .defaultFallback, language: .hu)
        XCTAssertEqual(snap.title, "Webshop árazás")
        XCTAssertFalse(snap.mainValue.isEmpty)
        XCTAssertEqual(snap.rowCount, sheet.lines.count)
        XCTAssertEqual(snap.topRows.count, 3)

        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("kalk-widget-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        WidgetSnapshotStore.save(snap, directoryURL: tmpDir)
        let loaded = WidgetSnapshotStore.load(directoryURL: tmpDir)
        XCTAssertEqual(loaded?.sheetID, snap.sheetID)
        XCTAssertEqual(loaded?.mainValue, snap.mainValue)
    }

    func testSumExcludesCountsPercentagesAndPriorSubtotals() {
        let idItem1 = UUID()
        let lines: [TapeLine] = [
            TapeLine(id: idItem1, label: "Tétel 1", formula: "10000", format: .currency(.HUF)),
            TapeLine(label: "Adagszám", formula: "4", format: .number),
            TapeLine(label: "Kedvezmény %", formula: "15", format: .percent),
            TapeLine(label: "Származtatott", formula: "\(DecimalEngine.token(for: idItem1)) * 2", format: .currency(.HUF)),
            TapeLine(label: "Részösszeg", formula: "sum", format: .currency(.HUF)),
            TapeLine(label: "Tétel 2", formula: "5000", format: .currency(.HUF)),
            TapeLine(label: "Mindösszesen", formula: "sum", format: .currency(.HUF)),
        ]
        let sheet = CalcSheet(title: "Sum teszt", baseCurrency: .HUF, vatRate: 27, lines: lines)
        let eval = DecimalEngine.evaluate(sheet: sheet)

        // Részösszeg only sums Tétel 1 (10 000), ignoring Adagszám (4), Kedvezmény % (15), and Származtatott
        XCTAssertEqual(eval[4].roundedValue, Decimal(10000))
        // Mindösszesen sums Tétel 1 + Tétel 2 = 15 000, NOT double-counting Részösszeg!
        XCTAssertEqual(eval[6].roundedValue, Decimal(15000))
    }

    func testThousandsSpaceGroupingInQuickEntryAndEngine() {
        let parsed = QuickEntry.parse("liszt 1 200")
        XCTAssertEqual(parsed?.label, "liszt")
        XCTAssertEqual(parsed?.formula, "1 200")

        let sheet = CalcSheet(
            title: "Szóközök",
            baseCurrency: .HUF,
            vatRate: 27,
            lines: [
                TapeLine(label: "Liszt", formula: "1 200", format: .currency(.HUF)),
                TapeLine(label: "Nagy tétel", formula: "12 500 000,50 * 2", format: .currency(.EUR)),
            ]
        )
        let eval = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(eval[0].roundedValue, Decimal(1200))
        XCTAssertEqual(eval[1].roundedValue, Decimal(25_000_001))
    }

    func testSmartInsertionBeforeSumInInvoiceAndTripSplit() {
        var invoice = SheetTemplate.invoice.makeSheet(currency: .HUF, vatRate: 27, language: .hu)
        let beforeGross = DecimalEngine.evaluate(sheet: invoice).last?.roundedValue
        // Initial: 3*18000 (54000) + 42500 = 96500 net -> * 1.27 = 122 555 gross
        XCTAssertEqual(beforeGross, Decimal(122555))

        let newItem = TapeLine(label: "Kiszállítás", formula: "10 000", format: .currency(.HUF))
        let idx = DecimalEngine.insertionIndexForNewItem(in: invoice.lines, newLine: newItem)
        // Must insert at index 2 (right before "Nettó összesen = sum"), NOT at the end!
        XCTAssertEqual(idx, 2)
        invoice.lines.insert(newItem, at: idx)

        let afterEval = DecimalEngine.evaluate(sheet: invoice)
        // New net = 106 500 -> * 1.27 = 135 255 gross!
        XCTAssertEqual(afterEval.last?.roundedValue, Decimal(135255))
    }

    func testPercentFollowedByMulOrDiv() {
        let sheet = CalcSheet(
            title: "Percent Precedence",
            baseCurrency: .EUR,
            vatRate: 27,
            lines: [
                TapeLine(label: "Additive", formula: "1000 + 27%", format: .number),
                TapeLine(label: "VAT Divisor", formula: "1270 / (1 + vat%)", format: .number),
                TapeLine(label: "Percent Then Mul", formula: "100 + 50% * 200", format: .number),
                TapeLine(label: "Mul Then Percent", formula: "100 + 200 * 50%", format: .number),
            ]
        )
        let eval = DecimalEngine.evaluate(sheet: sheet)
        XCTAssertEqual(eval[0].roundedValue, Decimal(1270))
        XCTAssertEqual(eval[1].roundedValue, Decimal(1000))
        XCTAssertEqual(eval[2].roundedValue, Decimal(200))
        XCTAssertEqual(eval[3].roundedValue, Decimal(200))
    }
}
