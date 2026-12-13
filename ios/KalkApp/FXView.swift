import SwiftUI
import Charts
import KalkCore

struct FXView: View {
    @Bindable var vm: AppViewModel
    @State private var scrubbedPoint: FXHistoryPoint?
    @State private var swapTurn = 0.0
    @AppStorage("kalk.fxShowChart") private var showChart = false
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
                                .font(.system(size: 32, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(p.ink)
                        }
                        .padding(14)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.border, lineWidth: 1))
                        .overlay(alignment: .bottom) {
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
                            .offset(y: 21)
                        }
                        .zIndex(1)
                        .padding(.bottom, 6)

                        // Eredmény-kártya: a lényeg NAGYBAN
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(vm.l10n.fxYouGet.uppercased())
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .tracking(1)
                                    .foregroundStyle(p.inkMuted)
                                Spacer()
                                currencyPicker(selection: $vm.fxTo)
                            }
                            Text(Formatting.formatCurrency(quote.netTargetAmount, currency: quote.targetCurrency, decimalSeparator: sep))
                                .font(.system(size: 42, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(p.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentTransition(.numericText())
                                .animation(.spring(response: 0.32, dampingFraction: 0.82), value: quote.netTargetAmount)
                            HStack(spacing: 14) {
                                statPill(vm.l10n.fxFeeTotal,
                                         quote.feeInSource > 0 ? Formatting.formatCurrency(quote.feeInSource, currency: quote.sourceCurrency, decimalSeparator: sep) : "0",
                                         color: quote.feeInSource > 0 ? p.warning : p.positive)
                                statPill(vm.l10n.fxEffectiveRate,
                                         "1 \(quote.sourceCurrency.rawValue) = \(Formatting.formatDecimal(quote.effectiveRate, scale: quote.targetCurrency == .HUF ? 2 : 4, decimalSeparator: sep))",
                                         color: p.ink)
                            }
                        }
                        .padding(16)
                        .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(p.accent.opacity(0.35), lineWidth: 1))
                    }


                }

                providerPanel

                // Árfolyam-grafikon: alapból összecsukva, koppintásra nyílik
                if showChart {
                    tradingChartCard
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97, anchor: .top)),
                                                removal: .opacity))
                } else {
                    chartTeaser
                        .transition(.opacity)
                }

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
        // Revolut élő árfolyam: gépelés után 0,4 mp-cel, aztán percenként
        .task(id: "\(vm.fxFrom.rawValue)\(vm.fxTo.rawValue)\(vm.fxAmountString)\(vm.fxProvider.rawValue)") {
            guard vm.fxProvider == .revolut else { return }
            try? await Task.sleep(for: .milliseconds(400))
            while !Task.isCancelled {
                await vm.refreshRevolutLive()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    // MARK: - Szolgáltató / díj panel

    private func statPill(_ label: String, _ value: String, color: Color) -> some View {
        let p = vm.palette
        return VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(p.inkMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var providerPanel: some View {
        let p = vm.palette
        let sep = vm.language == .hu ? "," : "."
        let providers: [(FXProvider, String)] = [
            (.revolut, vm.l10n.fxProviderRevolut),
            (.ecb, vm.l10n.fxProviderECB),
            (.bank, vm.l10n.fxProviderBank),
            (.manual, vm.l10n.fxProviderManual),
        ]
        return VStack(alignment: .leading, spacing: 12) {
            SlidingSegment(items: providers, selection: $vm.fxProvider, palette: p)

            Group {
                switch vm.fxProvider {
                case .revolut:
                    let fees = vm.revolutFees
                    VStack(alignment: .leading, spacing: 10) {
                        SlidingSegment(items: RevolutPlan.allCases.map { ($0, $0.name) }, selection: $vm.revolutPlan, palette: p)
                        HStack(spacing: 8) {
                            Circle().fill(fees.isWeekend ? p.warning : p.positive).frame(width: 8, height: 8)
                                .shadow(color: (fees.isWeekend ? p.warning : p.positive).opacity(0.6), radius: 4)
                            Text(fees.isWeekend
                                 ? "\(vm.l10n.fxWeekendNow): +\(Formatting.formatDecimal(vm.revolutPlan.weekendPercent, scale: 1, decimalSeparator: sep))%"
                                 : vm.l10n.fxWeekdayNow)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(p.ink)
                        }
                        if let limit = vm.revolutPlan.monthlyLimitHUF {
                            HStack {
                                Text(vm.l10n.fxUsedThisMonth)
                                    .font(.system(size: 12))
                                    .foregroundStyle(p.inkSecondary)
                                Spacer()
                                fieldBox(text: $vm.revolutUsedString, unit: "Ft", width: 110)
                            }
                            Text("Limit: \(Formatting.formatCurrency(limit, currency: .HUF, decimalSeparator: sep))/hó · \(vm.l10n.fxOverLimit): +\(Formatting.formatDecimal(vm.revolutPlan.overLimitPercent, scale: 1, decimalSeparator: sep))%"
                                 + (fees.excessHUF > 0 ? " (\(Formatting.formatCurrency(fees.excessHUF, currency: .HUF, decimalSeparator: sep)))" : ""))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(fees.excessHUF > 0 ? p.warning : p.inkMuted)
                        }
                        liveStatus
                    }
                case .ecb:
                    Text(vm.l10n.fxECBDisclaimer)
                        .font(.system(size: 11.5))
                        .foregroundStyle(p.inkMuted)
                case .bank:
                    HStack {
                        Text(vm.l10n.fxBankHint)
                            .font(.system(size: 12))
                            .foregroundStyle(p.inkSecondary)
                        Spacer()
                        fieldBox(text: $vm.bankFeeString, unit: "%", width: 70)
                    }
                case .manual:
                    HStack {
                        Text("1 \(vm.fxFrom.rawValue) =")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(p.inkSecondary)
                        Spacer()
                        fieldBox(text: $vm.fxManualRateString, unit: vm.fxTo.rawValue, width: 110,
                                 placeholder: Formatting.formatDecimal(vm.rateTable.rate(from: vm.fxFrom, to: vm.fxTo), scale: 4, decimalSeparator: sep))
                    }
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
            .id(vm.fxProvider)
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.85), value: vm.fxProvider)
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.border, lineWidth: 1))
    }

    /// Összecsukott grafikon-sor: pár, árfolyam, változás — koppintásra kinyílik.
    private var chartTeaser: some View {
        let p = vm.palette
        let summary = vm.fxChartSummary
        let sep = vm.language == .hu ? "," : "."
        let color = summary.isPlaceholder ? p.inkMuted : (summary.isPositive ? p.positive : p.danger)
        return Button {
            Haptics.light()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { showChart = true }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "chart.xyaxis.line")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(color)
                Text("\(vm.fxFrom.rawValue)/\(vm.fxTo.rawValue)")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.ink)
                if !summary.isPlaceholder {
                    Text("\(summary.isPositive ? "+" : "")\(Formatting.formatDecimal(summary.changePercent, scale: 2, decimalSeparator: sep))% · \(vm.fxTimeframe.label(language: vm.language))")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(color)
                }
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(p.inkMuted)
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
        }
        .buttonStyle(PressStyle(scale: 0.97))
    }

    private var liveStatus: some View {
        let p = vm.palette
        let live = vm.revolutLiveForPair
        let hu = vm.language == .hu
        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"
        let text: String = {
            if !vm.revolutLiveEnabled { return hu ? "EKB-árfolyam + Revolut díjtáblázat" : "ECB rate + Revolut fee table" }
            if let live { return hu ? "Revolut élő árfolyam · \(tf.string(from: live.fetchedAt))" : "Revolut live rate · \(tf.string(from: live.fetchedAt))" }
            if vm.revolutLiveFailed { return hu ? "Revolut most nem elérhető – EKB-becslés" : "Revolut unavailable – ECB estimate" }
            return hu ? "Revolut árfolyam lekérése…" : "Fetching Revolut rate…"
        }()
        let color = live != nil ? p.positive : (vm.revolutLiveFailed ? p.warning : p.inkMuted)
        return HStack(spacing: 7) {
            Circle().fill(color).frame(width: 7, height: 7)
                .shadow(color: color.opacity(0.7), radius: live != nil ? 4 : 0)
                .phaseAnimator([1.0, 0.45]) { v, phase in v.opacity(live == nil && !vm.revolutLiveFailed && vm.revolutLiveEnabled ? phase : 1) }
            Text(text)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .contentTransition(.opacity)
        }
        .animation(.easeInOut, value: text)
    }

    private func fieldBox(text: Binding<String>, unit: String, width: CGFloat, placeholder: String = "0") -> some View {
        let p = vm.palette
        return HStack(spacing: 6) {
            TextField(placeholder, text: text)
                .decimalKeyboard()
                .multilineTextAlignment(.trailing)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundStyle(p.ink)
                .frame(width: width)
            Text(unit)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(p.inkMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(p.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(p.border, lineWidth: 1))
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
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { showChart = false }
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(p.inkMuted)
                        .frame(width: 26, height: 22)
                }
                .buttonStyle(PressStyle(scale: 0.9))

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
