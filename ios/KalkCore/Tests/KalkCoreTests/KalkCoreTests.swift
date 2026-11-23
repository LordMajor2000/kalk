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
