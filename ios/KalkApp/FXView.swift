import SwiftUI
import Charts
import KalkCore

struct FXView: View {
    @Bindable var vm: AppViewModel
    @State private var scrubbedPoint: FXHistoryPoint?
    @State private var swapTurn = 0.0
    @State private var chartReveal: CGFloat = 0
    @Namespace private var tfNS

    private func revealChart() {
        chartReveal = 0
        withAnimation(.easeOut(duration: 0.7)) { chartReveal = 1 }
    }

    var body: some View {
        let p = vm.palette
        let quote = vm.fxQuote
        let sep = vm.language == .hu ? "," : "."

        ScrollView {
            VStack(spacing: 12) {
                // Ultra-Modern Trading Terminal Chart Card
                tradingChartCard

                // Stacked Send / Receive Cards with Swap Button
                ZStack {
                    VStack(spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vm.l10n.fxSend)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(p.inkMuted)
                                currencyPicker(selection: $vm.fxFrom)
                            }
                            Spacer()
                            TextField("0", text: $vm.fxAmountString)
                                .decimalKeyboard()
                                .multilineTextAlignment(.trailing)
                                .font(.system(size: 26, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(p.ink)
                        }
                        .padding(14)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.border, lineWidth: 1))

                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vm.l10n.fxReceive)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(p.inkMuted)
                                currencyPicker(selection: $vm.fxTo)
                            }
                            Spacer()
                            Text(Formatting.formatCurrency(quote.netTargetAmount, currency: quote.targetCurrency, decimalSeparator: sep))
                                .font(.system(size: 26, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(p.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .contentTransition(.numericText())
                                .animation(.spring(response: 0.32, dampingFraction: 0.82), value: quote.netTargetAmount)
                        }
                        .padding(14)
                        .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.borderStrong, lineWidth: 1))
                    }

                    Button {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) {
                            swapTurn += 180
                            vm.swapFXCurrencies()
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .rotationEffect(.degrees(swapTurn))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(p.accentInk)
                            .frame(width: 34, height: 34)
                            .background(p.accent, in: Circle())
                            .overlay(Circle().stroke(p.background, lineWidth: 3))
                            .shadow(color: p.accent.opacity(0.4), radius: 8, y: 3)
                    }
                    .buttonStyle(KeyPressStyle(pressedScale: 0.85))
                }

                // Custom Rate & Manual Fee Controls
                VStack(spacing: 10) {
                    Toggle(isOn: $vm.fxUseManualRate) {
                        Text(vm.l10n.fxManualRate)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(p.ink)
                    }
                    .tint(p.accent)

                    if vm.fxUseManualRate {
                        HStack {
                            Text("1 \(vm.fxFrom.rawValue) =")
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(p.inkSecondary)
                            TextField(
                                Formatting.formatDecimal(vm.rateTable.rate(from: vm.fxFrom, to: vm.fxTo), scale: 4, decimalSeparator: sep),
                                text: $vm.fxManualRateString
                            )
                            .decimalKeyboard()
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(p.background, in: RoundedRectangle(cornerRadius: 8))
                            Text(vm.fxTo.rawValue)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(p.inkSecondary)
                        }
                    }

                    Picker("", selection: $vm.fxFeeChoice) {
                        Text(vm.l10n.fxFeeNone).tag(FXFeeChoice.none)
                        Text(vm.l10n.fxFeePercent).tag(FXFeeChoice.percent)
                        Text(vm.l10n.fxFeeFixed).tag(FXFeeChoice.fixed)
                    }
                    .pickerStyle(.segmented)

                    if vm.fxFeeChoice != .none {
                        HStack {
                            Text(vm.l10n.fxFeeRow)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(p.inkSecondary)
                            Spacer()
                            TextField("0", text: $vm.fxFeeValueString)
                                .decimalKeyboard()
                                .multilineTextAlignment(.trailing)
                                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                .frame(width: 90)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(p.background, in: RoundedRectangle(cornerRadius: 8))
                            Text(vm.fxFeeChoice == .percent ? "%" : vm.fxFrom.rawValue)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(p.inkSecondary)
                        }
                    }
                }
                .padding(14)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(p.border, lineWidth: 1))

                // Insert Frozen Rate into Tape
                Button {
                    vm.insertFrozenFXIntoTape()
                } label: {
                    Text(vm.l10n.fxInsertFrozen)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(p.accentInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(p.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
        }
        .onChange(of: vm.fxFrom) { _, _ in vm.reloadFXChartImmediate() }
        .onChange(of: vm.fxTo) { _, _ in vm.reloadFXChartImmediate() }
        .task { await vm.fetchLiveFXChart() }
    }

    // MARK: - Trading Terminal Chart Card

    private var tradingChartCard: some View {
        let p = vm.palette
        let summary = vm.fxChartSummary
        let sep = vm.language == .hu ? "," : "."
        let lineColor = summary.isPlaceholder ? p.inkMuted : (summary.isPositive ? p.positive : p.danger)
        let displayRate = scrubbedPoint?.rate ?? summary.latestRate
        let displayDate = scrubbedPoint?.dateString ?? vm.rateTable.publicationDate
        let rateScale = vm.fxTo == .HUF ? 2 : 4

        let minY = NSDecimalNumber(decimal: summary.minRate).doubleValue
        let maxY = NSDecimalNumber(decimal: summary.maxRate).doubleValue
        let pad = max((maxY - minY) * 0.14, maxY * 0.002)

        return VStack(alignment: .leading, spacing: 10) {
            // Pair Title + Delta Badge + Refresh
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Text("\(vm.fxFrom.rawValue) / \(vm.fxTo.rawValue)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.ink)

                    let sign = summary.isPositive ? "+" : ""
                    let pctText = summary.isPlaceholder
                        ? vm.l10n.noHistory
                        : "\(sign)\(Formatting.formatDecimal(summary.changePercent, scale: 2, decimalSeparator: sep))%"
                    Text(pctText)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(lineColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(lineColor.opacity(0.15), in: Capsule())
                }

                Spacer()

                Button {
                    Task { await vm.refreshECBRates() }
                } label: {
                    if vm.isRefreshingRates || vm.isLoadingChart {
                        ProgressView().controlSize(.mini)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .bold))
                            Text("EKB")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundStyle(p.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(p.surfaceElevated, in: Capsule())
                    }
                }
            }

            // Hero Scrubbed Rate + Date
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Formatting.formatDecimal(displayRate, scale: rateScale, decimalSeparator: sep))
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: displayRate)
                    .monospacedDigit()
                    .foregroundStyle(p.ink)
                Text(vm.fxTo.symbol)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.inkSecondary)
                Spacer()
                Text(displayDate)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(scrubbedPoint != nil ? p.accent : p.inkMuted)
            }

            // Interactive Swift Charts Line + Gradient Area
            Chart {
                // Opening baseline reference line
                RuleMark(y: .value("Open", NSDecimalNumber(decimal: summary.firstRate).doubleValue))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(p.inkMuted.opacity(0.35))

                ForEach(Array(summary.points.enumerated()), id: \.element.id) { idx, pt in
                    AreaMark(
                        x: .value("Index", idx),
                        yStart: .value("Floor", minY - pad),
                        yEnd: .value("Rate", pt.doubleRate)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [lineColor.opacity(0.28), lineColor.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Index", idx),
                        y: .value("Rate", pt.doubleRate)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(lineColor)
                }

                // Active Scrubbing Crosshair & Glowing Dot
                if let active = scrubbedPoint,
                   let activeIdx = summary.points.firstIndex(of: active) {
                    RuleMark(x: .value("Scrub", activeIdx))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .foregroundStyle(p.inkMuted.opacity(0.6))

                    PointMark(
                        x: .value("Scrub", activeIdx),
                        y: .value("Rate", active.doubleRate)
                    )
                    .symbolSize(64)
                    .foregroundStyle(lineColor)
                }
            }
            .chartYScale(domain: (minY - pad)...(maxY + pad))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 124)
            // „rajzolódó” görbe: balról jobbra feltáruló maszk minden új adatsornál
            .mask(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().frame(width: g.size.width * chartReveal)
                }
            }
            .onAppear { revealChart() }
            .onChange(of: summary.points.map(\.dateString)) { _, _ in revealChart() }
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: summary.isPlaceholder)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let xPos = value.location.x
                                    guard geo.size.width > 0, !summary.points.isEmpty else { return }
                                    let ratio = min(1, max(0, xPos / geo.size.width))
                                    let idx = Int(round(ratio * Double(summary.points.count - 1)))
                                    let pt = summary.points[idx]
                                    if scrubbedPoint?.id != pt.id {
                                        Haptics.light()
                                        scrubbedPoint = pt
                                    }
                                }
                                .onEnded { _ in
                                    scrubbedPoint = nil
                                }
                        )
                }
            }

            // Timeframe Selector Pills (1H · 1HÓ · 3HÓ · 1ÉV)
            HStack(spacing: 4) {
                ForEach(FXTimeframe.allCases) { tf in
                    let active = vm.fxTimeframe == tf
                    Button {
                        vm.selectFXTimeframe(tf)
                    } label: {
                        Text(tf.label(language: vm.language))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(active ? p.accentInk : p.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                            .background(active ? Color.clear : p.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .background {
                                if active {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(p.accent)
                                        .matchedGeometryEffect(id: "tf", in: tfNS)
                                }
                            }
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: active)
                    }
                    .buttonStyle(PressStyle(scale: 0.94))
                }
            }

            // Trader Mini-Stats: Min · Avg · Max + Range Position Bar
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(p.surfaceElevated)
                            .frame(height: 4)
                        Capsule()
                            .fill(lineColor.opacity(0.65))
                            .frame(width: max(8, geo.size.width * summary.rangePosition), height: 4)
                        Circle()
                            .fill(lineColor)
                            .frame(width: 9, height: 9)
                            .offset(x: max(0, min(geo.size.width - 9, geo.size.width * summary.rangePosition - 4.5)))
                    }
                }
                .frame(height: 10)

                HStack {
                    statChip(label: "MIN", value: Formatting.formatDecimal(summary.minRate, scale: rateScale, decimalSeparator: sep))
                    Spacer()
                    statChip(label: vm.language == .hu ? "ÁTLAG" : "AVG", value: Formatting.formatDecimal(summary.avgRate, scale: rateScale, decimalSeparator: sep))
                    Spacer()
                    statChip(label: "MAX", value: Formatting.formatDecimal(summary.maxRate, scale: rateScale, decimalSeparator: sep))
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(p.border, lineWidth: 1)
        )
    }

    private func statChip(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(vm.palette.inkMuted)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(vm.palette.inkSecondary)
        }
    }

    private func currencyPicker(selection: Binding<CurrencyCode>) -> some View {
        let p = vm.palette
        return Menu {
            ForEach(CurrencyCode.allCases) { code in
                Button {
                    Haptics.light()
                    selection.wrappedValue = code
                } label: {
                    Text("\(code.rawValue) · \(code.symbol)")
                }
            }
        } label: {
            HStack(spacing: 8) {
                CurrencyMonogram(code: selection.wrappedValue, palette: p, size: 32)
                Text(selection.wrappedValue.rawValue)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(p.ink)
                    .contentTransition(.interpolate)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(p.inkMuted)
            }
        }
    }

    private func breakdownRow(label: String, value: String, valueColor: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(vm.palette.inkSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(valueColor)
        }
    }
}
