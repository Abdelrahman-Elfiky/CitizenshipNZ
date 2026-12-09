import SwiftUI
import WidgetKit

// Home screen countdown widget. The Flutter app is the single source of truth for eligibility: it pushes a JSON
// snapshot into the shared App Group. This file only renders it and keeps "days left" current with calendar maths
// (it contains no eligibility rules).
//
// Colours and state wording follow the Android widget (WidgetRenderer.kt); the layouts are iOS's own, built around a
// progress ring. The ring shows the share of time passed between the residency start and the engine's earliest date.
// The entry point is CitizenshipWidgetBundle.swift.

/// The APP_GROUP_ID build setting, the same value the app writes with.
private let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String ?? ""
private let snapshotKey = "cnz.widget.snapshot"

private let navy = Color(red: 0x0B / 255, green: 0x1B / 255, blue: 0x33 / 255)
private let periwinkle = Color(red: 0x8F / 255, green: 0xA2 / 255, blue: 0xFF / 255)
private let sky = Color(red: 0x7D / 255, green: 0xD3 / 255, blue: 0xFC / 255)
private let mint = Color(red: 0x4A / 255, green: 0xDE / 255, blue: 0x80 / 255)
private let gold = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
private let navyLight = Color(red: 0x17 / 255, green: 0x2C / 255, blue: 0x4F / 255)
/// Android's secondary text colour, #B8FFFFFF.
private let muted = Color.white.opacity(0xB8 / 255.0)

/// Snapshot dates are Gregorian whatever calendar the phone is set to (Android uses GregorianCalendar too).
private var gregorian: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .current
    return c
}

enum CountdownKind { case pending, eligible, none, missing }

struct CountdownEntry: TimelineEntry {
    var date: Date
    let kind: CountdownKind
    let days: Int
    let dateLabel: String?
    let progress: Double
    /// Residency start, for the large widget.
    var startLabel: String? = nil
}

// MARK: - Reading the snapshot and deciding what to show

private func isoDate(_ s: String?) -> Date? {
    guard let s = s else { return nil }
    let p = s.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]
    return gregorian.date(from: c) // local calendar day, so time zones and leap years behave
}

private func label(_ d: Date) -> String {
    let f = DateFormatter(); f.calendar = gregorian; f.dateFormat = "d MMMM yyyy"; f.locale = Locale(identifier: "en_NZ")
    return f.string(from: d)
}

/// Pure: what to show on [day]. Only "has the engine's earliest date arrived" and the elapsed fraction live here.
func makeEntry(json: [String: Any]?, on day: Date) -> CountdownEntry {
    var entry = countdownEntry(json: json, on: day)
    if entry.kind != .missing { entry.startLabel = isoDate(json?["visaIso"] as? String).map(label) }
    return entry
}

private func countdownEntry(json: [String: Any]?, on day: Date) -> CountdownEntry {
    let cal = gregorian
    let today = cal.startOfDay(for: day)
    guard let j = json, let status = j["status"] as? String else {
        return CountdownEntry(date: today, kind: .missing, days: 0, dateLabel: nil, progress: 0)
    }
    let earliest = isoDate(j["earliestIso"] as? String)
    let visa = isoDate(j["visaIso"] as? String)
    switch status {
    case "pending":
        guard let e = earliest else { return CountdownEntry(date: today, kind: .missing, days: 0, dateLabel: nil, progress: 0) }
        let days = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: e)).day ?? 0
        if days <= 0 { return CountdownEntry(date: today, kind: .eligible, days: 0, dateLabel: label(e), progress: 1) }
        var p = 0.0
        if let v = visa {
            let total = Double(cal.dateComponents([.day], from: cal.startOfDay(for: v), to: cal.startOfDay(for: e)).day ?? 0)
            let done = Double(cal.dateComponents([.day], from: cal.startOfDay(for: v), to: today).day ?? 0)
            if total > 0 { p = min(max(done / total, 0), 1) }
        }
        return CountdownEntry(date: today, kind: .pending, days: days, dateLabel: label(e), progress: p)
    case "eligible":
        return CountdownEntry(date: today, kind: .eligible, days: 0, dateLabel: earliest.map(label), progress: 1)
    case "none":
        return CountdownEntry(date: today, kind: .none, days: 0, dateLabel: nil, progress: 0)
    default:
        return CountdownEntry(date: today, kind: .missing, days: 0, dateLabel: nil, progress: 0)
    }
}

private func readSnapshot() -> [String: Any]? {
    guard let raw = UserDefaults(suiteName: appGroup)?.string(forKey: snapshotKey),
          let data = raw.data(using: .utf8),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    return obj
}

// MARK: - Timeline

struct CountdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        CountdownEntry(date: Date(), kind: .pending, days: 248, dateLabel: "14 July 2027", progress: 0.62,
                       startLabel: "14 July 2022")
    }

    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        // Real data whenever the app has saved some; the sample is only for the gallery before that.
        let json = readSnapshot()
        completion(json == nil && context.isPreview ? placeholder(in: context) : makeEntry(json: json, on: Date()))
    }

    /// One entry per calendar day for the next 14 days, so the number ticks over at midnight without waking the app;
    /// then WidgetKit asks again. The app also calls reloadAllTimelines whenever it pushes new data.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        let json = readSnapshot()
        let cal = gregorian
        let start = cal.startOfDay(for: Date())
        var entries: [CountdownEntry] = []
        for offset in 0..<14 {
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { continue }
            var e = makeEntry(json: json, on: day)
            e.date = offset == 0 ? Date() : day
            entries.append(e)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

private func accent(_ e: CountdownEntry) -> Color {
    switch e.kind {
    case .eligible: return mint
    case .none: return gold
    case .missing: return periwinkle
    case .pending: return e.progress >= 0.75 ? mint : (e.progress >= 0.4 ? sky : periwinkle)
    }
}

/// Rounded down, and never 100% while days remain.
private func percent(_ e: CountdownEntry) -> Int {
    e.kind == .pending ? min(Int(e.progress * 100), 99) : (e.kind == .eligible ? 100 : 0)
}

private func status(_ e: CountdownEntry) -> String {
    switch e.kind {
    case .eligible: return "Eligible"
    case .none: return "No date yet"
    case .missing: return "Not set up"
    case .pending: return e.progress >= 0.75 ? "Almost there" : "On your way"
    }
}

/// One short next step for the states that have no countdown.
private func action(_ e: CountdownEntry) -> String {
    switch e.kind {
    case .eligible: return "Open for details"
    case .none: return "Review your trips"
    case .missing: return "Add residency date"
    case .pending: return ""
    }
}

private func spoken(_ e: CountdownEntry) -> String {
    guard e.kind == .pending else { return "\(status(e)). \(action(e))" }
    let date = e.dateLabel.map { ", eligible from \($0)" } ?? ""
    return "\(e.days) \(e.days == 1 ? "day" : "days") left\(date). \(percent(e)) percent of the time has passed."
}

private func url(_ e: CountdownEntry) -> URL {
    URL(string: e.kind == .missing ? "citizenshipnz://residency" : "citizenshipnz://dashboard")!
}

/// The black kiwi on a white rounded tile (widget_logo_bg.xml: 7dp corners).
struct LogoTile: View {
    var size: CGFloat
    var inset: CGFloat
    var body: some View {
        Image("kiwi")
            .resizable().scaledToFit()
            .padding(inset)
            .frame(width: size, height: size)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .accessibilityLabel("CitizenshipNZ")
    }
}

/// The progress ring with the one most important figure inside it. It scales with the space it is given.
struct CountdownRing: View {
    let e: CountdownEntry

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let line = side * 0.085
            ZStack {
                Circle().stroke(Color.white.opacity(0.10), lineWidth: line)
                Circle()
                    .trim(from: 0, to: CGFloat(e.kind == .eligible ? 1 : e.progress))
                    .stroke(accent(e), style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                center(side).padding(.horizontal, line * 1.8)
            }
            .padding(line / 2) // keeps the stroke inside the box
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder private func center(_ side: CGFloat) -> some View {
        VStack(spacing: 0) {
            if e.kind == .pending {
                Text("\(e.days)")
                    .font(.system(size: side * 0.28, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1).minimumScaleFactor(0.5)
            } else {
                Image(systemName: e.kind == .eligible ? "checkmark" : (e.kind == .none ? "questionmark" : "plus"))
                    .font(.system(size: side * 0.24, weight: .bold))
                    .foregroundColor(.white)
            }
            Text(unit)
                .font(.system(size: max(9, side * 0.075), weight: .bold)).tracking(0.6)
                .foregroundColor(accent(e))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var unit: String {
        switch e.kind {
        case .pending: return e.days == 1 ? "DAY LEFT" : "DAYS LEFT"
        case .eligible: return "ELIGIBLE"
        case .none: return "NO DATE"
        case .missing: return "SET UP"
        }
    }
}

/// A small heading over a value.
struct Fact: View {
    let title: String
    let value: String
    var size: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 10, weight: .semibold)).tracking(0.5)
                .foregroundColor(muted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: size, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatusPill: View {
    let e: CountdownEntry

    var body: some View {
        Text(status(e))
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(accent(e))
            .lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(accent(e).opacity(0.16)))
    }
}

/// One thing only: the ring, with the expected date under it.
struct SmallView: View {
    let e: CountdownEntry

    var body: some View {
        VStack(spacing: 6) {
            CountdownRing(e: e)
            Text(e.kind == .pending ? (e.dateLabel ?? "") : action(e))
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(muted)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

/// Ring on the left; status, the date and the share of time passed on the right.
struct MediumView: View {
    let e: CountdownEntry

    var body: some View {
        HStack(spacing: 16) {
            CountdownRing(e: e)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    StatusPill(e: e)
                    Spacer(minLength: 0)
                    LogoTile(size: 24, inset: 3)
                }
                Spacer(minLength: 6)
                if let d = e.dateLabel {
                    Fact(title: "ELIGIBLE FROM", value: d, size: 19)
                } else {
                    Text(action(e))
                        .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                if e.kind == .pending {
                    Label("\(percent(e))% of time passed", systemImage: "clock")
                        .font(.system(size: 11)).foregroundColor(muted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
    }
}

/// A compact dashboard: status, a large ring, then the start and eligibility dates.
struct LargeView: View {
    let e: CountdownEntry

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                LogoTile(size: 26, inset: 3)
                Text("Citizenship")
                    .font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                StatusPill(e: e)
            }
            CountdownRing(e: e).frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(e.kind == .pending ? "\(percent(e))% of time passed" : action(e))
                .font(.system(size: 12, weight: .semibold)).foregroundColor(muted)
                .lineLimit(1)
            if e.startLabel != nil || e.dateLabel != nil {
                HStack(spacing: 12) {
                    if let start = e.startLabel { Fact(title: "RESIDENT SINCE", value: start) }
                    if let d = e.dateLabel { Fact(title: "ELIGIBLE FROM", value: d) }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.07)))
            }
        }
    }
}

@available(iOSApplicationExtension 16.0, *)
struct LockRectangularView: View {
    let e: CountdownEntry
    var body: some View {
        VStack(alignment: .leading) {
            Text("CitizenshipNZ").font(.caption2).bold()
            switch e.kind {
            case .pending: Text("\(e.days) days left").font(.headline)
            case .eligible: Text("You're eligible!").font(.headline)
            case .none: Text("No date yet").font(.headline)
            case .missing: Text("Finish setup").font(.headline)
            }
            if let d = e.dateLabel, e.kind == .pending { Text(d).font(.caption2) }
        }
    }
}

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) var family
    let e: CountdownEntry

    var body: some View {
        content
            .widgetURL(url(e))
            .containerBackgroundIfAvailable(LinearGradient(
                gradient: Gradient(colors: [navyLight, navy]), startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    @ViewBuilder var content: some View {
        switch family {
        case .systemSmall:
            SmallView(e: e).padding(12)
                .accessibilityElement(children: .ignore).accessibility(label: Text(spoken(e)))
        case .systemMedium:
            MediumView(e: e).padding(14)
                .accessibilityElement(children: .ignore).accessibility(label: Text(spoken(e)))
        case .systemLarge, .systemExtraLarge:
            LargeView(e: e).padding(16)
        default:
            if #available(iOSApplicationExtension 16.0, *), family == .accessoryRectangular {
                LockRectangularView(e: e)
            } else {
                SmallView(e: e).padding(12)
            }
        }
    }
}

extension View {
    /// iOS 17 requires containerBackground; earlier versions paint the background directly.
    @ViewBuilder func containerBackgroundIfAvailable<Background: View>(_ background: Background) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) { background }
        } else {
            self.frame(maxWidth: .infinity, maxHeight: .infinity).background(background)
        }
    }
}

extension WidgetConfiguration {
    /// iOS 17 adds its own margins; the layouts already use Android's padding.
    func contentMarginsDisabledIfAvailable() -> some WidgetConfiguration {
        if #available(iOSApplicationExtension 17.0, *) {
            return self.contentMarginsDisabled()
        } else {
            return self
        }
    }
}

// MARK: - Widget (registered by CitizenshipWidgetBundle)

struct CitizenshipWidget: Widget {
    let kind = "CitizenshipCountdown"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CountdownProvider()) { entry in
            CountdownWidgetView(e: entry)
        }
        .configurationDisplayName("Citizenship countdown")
        .description("Days left until your citizenship eligibility date.")
        .supportedFamilies(supportedFamilies)
        .contentMarginsDisabledIfAvailable()
    }

    private var supportedFamilies: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) {
            return [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular]
        }
        return [.systemSmall, .systemMedium, .systemLarge]
    }
}
