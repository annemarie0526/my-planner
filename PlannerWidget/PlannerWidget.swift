import SwiftUI
import WidgetKit

@main
struct PlannerWidgets: WidgetBundle {
    var body: some Widget { PlannerWidget() }
}

struct PlannerWidget: Widget {
    private var families: [WidgetFamily] {
        var all: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
        #if os(iOS)
        all += [.accessoryCircular, .accessoryRectangular, .accessoryInline]
        #endif
        return all
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Planner", provider: Provider()) { WidgetView(entry: $0) }
            .configurationDisplayName("My Planner")
            .description("Your word for the year, the date, and the way into your planner.")
            .supportedFamilies(families)
            .contentMarginsDisabled()
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let word: String
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, word: "2027") }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, word: SharedWord.current))
    }

    /// One picture for now and one for each change of light, two days ahead.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let word = SharedWord.current, now = Date.now, calendar = Calendar.current
        let turns = (0...2).flatMap { day in
            Sky.hours.compactMap { hour in
                calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: now))
                    .flatMap { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: $0) }
            }
        }
        completion(Timeline(entries: [Entry(date: now, word: word)] + turns.filter { $0 > now }.map { Entry(date: $0, word: word) }, policy: .atEnd))
    }
}

private let ink = Color(0xEEF5F8), soft = Color(0xEEF5F8, 0.8), teal = Color(0x8BCED3), onTeal = Color(0x0F2F38)

struct WidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    private var word: String { entry.word.isEmpty ? "My planner" : entry.word }
    private var day: String { entry.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) }
    private var sky: Sky { Sky(hour: Calendar.current.component(.hour, from: entry.date)) }

    var body: some View {
        switch family {
        #if os(iOS)
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: "water.waves").font(.system(size: 20))
                Text("2027").font(.system(size: 15, weight: .semibold))
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(word).font(.system(size: 20, weight: .semibold)).minimumScaleFactor(0.6)
                Text("My word for 2027").font(.system(size: 15)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        case .accessoryInline:
            Text("2027: \(word)").containerBackground(.clear, for: .widget)
        #endif
        default:
            home
                .foregroundStyle(ink)
                .containerBackground(for: .widget) { background }
                .environment(\.colorScheme, .dark)
        }
    }

    private var background: some View {
        GeometryReader { room in
            let w = room.size.width
            switch family {
            case .systemSmall:
                Landscape(sky: sky, shore: 58, house: CGPoint(x: w * 0.34, y: 66), scale: 0.9, moon: CGPoint(x: w * 0.17, y: 28), moonSize: 8)
            case .systemExtraLarge:
                let x = 208 + ((w - 64) / 2 - 192) / 2
                Landscape(sky: sky, shore: 72, house: CGPoint(x: x, y: 82), scale: 1.05, moon: CGPoint(x: x + 44, y: 30), moonSize: 12)
            default:
                Landscape(sky: sky, shore: 74, house: CGPoint(x: 208 + (w - 208) / 2, y: 84), scale: 1.05, moon: CGPoint(x: w - 40, y: 30), moonSize: 12)
            }
        }
    }

    @ViewBuilder private var home: some View {
        Group {
            switch family {
            case .systemSmall:
                VStack(alignment: .trailing, spacing: 0) {
                    arrow.font(.system(size: 17, weight: .bold)).foregroundStyle(onTeal).frame(width: 36, height: 36).background(teal, in: .circle)
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 0) {
                        wordText(28)
                        Text(day).font(.system(size: 13)).foregroundStyle(soft)
                    }
                    .glass(horizontal: 14, vertical: 9)
                }
            case .systemMedium:
                top
            case .systemExtraLarge:
                HStack(spacing: 32) {
                    VStack(spacing: 12) { top.frame(height: 120); YearDots(date: entry.date) }
                    MonthGrid(date: entry.date)
                }
            default:
                VStack(spacing: 12) { top.frame(height: 114); MonthGrid(date: entry.date) }
            }
        }
        .lineLimit(1)
        .padding(16)
    }

    private var arrow: some View { Image(systemName: "arrow.right") }

    private func wordText(_ size: CGFloat) -> some View {
        Text(word).font(.system(size: size, weight: .bold)).minimumScaleFactor(0.45).widgetAccentable()
    }

    private var top: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("My word for 2027").font(.system(size: 15)).foregroundStyle(soft)
                wordText(34)
                Spacer(minLength: 0)
                Text(day).font(.system(size: 15, weight: .semibold))
            }
            .glass()
            .frame(width: 192)
            Spacer(minLength: 0)
            HStack(spacing: 6) { Text("Open"); arrow }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(onTeal)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(teal, in: .capsule)
        }
    }
}

struct MonthGrid: View {
    let date: Date

    var body: some View {
        let calendar = Calendar.current
        let first = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let blank = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let today = calendar.component(.day, from: date)
        let names = calendar.veryShortStandaloneWeekdaySymbols
        VStack(alignment: .leading, spacing: 4) {
            Text(date.formatted(.dateTime.month(.wide).year())).font(.system(size: 15, weight: .semibold))
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ForEach(0..<7, id: \.self) { Text(names[($0 + calendar.firstWeekday - 1) % 7]).foregroundStyle(soft).cell() }
                }
                ForEach(0..<((blank + count + 6) / 7), id: \.self) { week in
                    GridRow {
                        ForEach(0..<7, id: \.self) { column in
                            let n = week * 7 + column - blank + 1
                            Text(1...count ~= n ? "\(n)" : " ")
                                .fontWeight(n == today ? .bold : .regular)
                                .foregroundStyle(n == today ? onTeal : ink)
                                .cell()
                                .background { if n == today { Circle().fill(teal).frame(maxWidth: 24, maxHeight: 24) } }
                        }
                    }
                }
            }
            .font(.system(size: 13))
        }
        .glass()
    }
}

struct YearDots: View {
    let date: Date

    var body: some View {
        let calendar = Calendar.current
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let total = calendar.range(of: .day, in: .year, for: date)?.count ?? 365
        VStack(alignment: .leading, spacing: 8) {
            Text("Day \(day) of \(total) in \(calendar.component(.year, from: date), format: .number.grouping(.never))").font(.system(size: 15, weight: .semibold))
            Canvas { context, size in
                let columns = 28, rows = (total + columns - 1) / columns
                let step = min(size.width / CGFloat(columns), size.height / CGFloat(rows)), dot = step * 0.74
                for i in 0..<total {
                    let place = CGRect(x: CGFloat(i % columns) * step, y: CGFloat(i / columns) * step, width: dot, height: dot)
                    context.fill(Path(ellipseIn: place), with: .color(i < day ? teal : ink.opacity(0.2)))
                }
            }
            .accessibilityHidden(true)
        }
        .glass()
    }
}

private extension View {
    func cell() -> some View { frame(maxWidth: .infinity, maxHeight: .infinity) }

    /// Widgets cannot blur what is behind them, so the glass is a dark see-through panel with a light edge.
    func glass(horizontal: CGFloat = 16, vertical: CGFloat = 12) -> some View {
        padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(0x10252F, 0.82), in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.2)) }
    }
}

#Preview(as: .systemMedium) { PlannerWidget() } timeline: { Entry(date: .now, word: "Word") }
