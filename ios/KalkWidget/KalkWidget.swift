import WidgetKit
import SwiftUI
import KalkCore

struct KalkWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSheetSnapshot
}

struct KalkWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> KalkWidgetEntry {
        KalkWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (KalkWidgetEntry) -> Void) {
        let snap = WidgetSnapshotStore.load() ?? .placeholder
        completion(KalkWidgetEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<KalkWidgetEntry>) -> Void) {
        let snap = WidgetSnapshotStore.load() ?? .placeholder
        let entry = KalkWidgetEntry(date: Date(), snapshot: snap)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct KalkWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: KalkWidgetEntry

    private let bg = Color(red: 0.04, green: 0.04, blue: 0.05)
    private let surface = Color(red: 0.09, green: 0.09, blue: 0.11)
    private let ink = Color(red: 0.98, green: 0.98, blue: 0.98)
    private let muted = Color(red: 0.52, green: 0.52, blue: 0.56)
    private let accent = Color(red: 0.39, green: 0.40, blue: 0.95)
    private let positive = Color(red: 0.13, green: 0.77, blue: 0.37)

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        #if os(iOS)
        case .accessoryRectangular:
            accessoryRectangularView
        case .accessoryCircular:
            accessoryCircularView
        #endif
        default:
            smallView
        }
    }

    private var smallView: some View {
        let s = entry.snapshot
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("KALK")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                Spacer()
                Text(s.vatRateText)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(muted)
            }

            Spacer(minLength: 2)

            Text(s.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(muted)
                .lineLimit(1)

            Text(s.mainValue)
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(ink)
                .minimumScaleFactor(0.65)
                .lineLimit(1)

            Text(s.mainLabel)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(positive)
                .lineLimit(1)

            Spacer(minLength: 2)

            HStack {
                Text("EUR")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(muted)
                Text(s.eurHufRate)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ink.opacity(0.85))
                Spacer()
                Text("\(s.rowCount) sor")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(muted)
            }
        }
        .widgetURL(URL(string: "kalk://sheet/\(s.sheetID.uuidString)"))
        .containerBackground(bg, for: .widget)
    }

    private var mediumView: some View {
        let s = entry.snapshot
        return HStack(spacing: 14) {
            // Left: Active sheet summary + quick deep-links
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text("KALK")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(accent)
                    Text(s.vatRateText)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(muted)
                }

                Text(s.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)

                Text(s.mainValue)
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)

                Text(s.mainLabel)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(positive)
                    .lineLimit(1)

                Spacer(minLength: 4)

                HStack(spacing: 5) {
                    quickLink("Szalag", url: "kalk://tape")
                    quickLink("FX", url: "kalk://fx")
                    quickLink("AI", url: "kalk://ai")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right: Top 3 rows preview
            VStack(alignment: .leading, spacing: 6) {
                ForEach(s.topRows.prefix(3)) { row in
                    HStack {
                        Text(row.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(muted)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(row.value)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(row.isHighlighted ? positive : ink)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Spacer(minLength: 0)
                HStack {
                    Text("EKB EUR")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(muted)
                    Spacer()
                    Text(s.eurHufRate)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ink.opacity(0.85))
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity)
        }
        .containerBackground(bg, for: .widget)
    }

    private func quickLink(_ title: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(surface, in: Capsule())
        }
    }

    #if os(iOS)
    private var accessoryRectangularView: some View {
        let s = entry.snapshot
        return VStack(alignment: .leading, spacing: 2) {
            Text(s.title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .widgetAccentable()
            Text(s.mainValue)
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text("EUR \(s.eurHufRate)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .widgetURL(URL(string: "kalk://sheet/\(s.sheetID.uuidString)"))
        .containerBackground(.clear, for: .widget)
    }

    private var accessoryCircularView: some View {
        VStack(spacing: 1) {
            Image(systemName: "plus.forwardslash.minus")
                .font(.system(size: 14, weight: .bold))
            Text("KALK")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
        }
        .widgetURL(URL(string: "kalk://simple"))
        .containerBackground(.clear, for: .widget)
    }
    #endif
}

struct KalkMainWidget: Widget {
    let kind: String = "KalkMainWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: KalkWidgetProvider()) { entry in
            KalkWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("KALK")
        .description("Aktív lap eredménye, gyorsindító és EKB árfolyam.")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        #if os(iOS)
        return [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular]
        #else
        return [.systemSmall, .systemMedium]
        #endif
    }
}

@main
struct KalkWidgetBundle: WidgetBundle {
    var body: some Widget {
        KalkMainWidget()
    }
}
