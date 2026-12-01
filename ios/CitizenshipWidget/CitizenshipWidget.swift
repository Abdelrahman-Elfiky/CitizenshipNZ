import SwiftUI
import WidgetKit

// Home screen countdown widget. The Flutter app is the single source of truth for eligibility: it pushes a JSON
// snapshot into the shared App Group. This file only renders it and keeps "days left" current with calendar maths
// (it contains no eligibility rules).

private let appGroup = "group.nz.citizenship.citizenshipnz"
private let snapshotKey = "cnz.widget.snapshot"

private let navy = Color(red: 0x0B / 255, green: 0x1B / 255, blue: 0x33 / 255)
private let periwinkle = Color(red: 0x8F / 255, green: 0xA2 / 255, blue: 0xFF / 255)
private let sky = Color(red: 0x7D / 255, green: 0xD3 / 255, blue: 0xFC / 255)
private let mint = Color(red: 0x4A / 255, green: 0xDE / 255, blue: 0x80 / 255)
private let gold = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)

enum CountdownKind { case pending, eligible, none, missing }

struct CountdownEntry: TimelineEntry {
    let date: Date
    let kind: CountdownKind
    let days: Int
    let dateLabel: String?
    let progress: Double
}

// MARK: - Reading the snapshot and deciding what to show

private func isoDate(_ s: String?) -> Date? {
    guard let s = s else { return nil }
    let p = s.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]
    return Calendar.current.date(from: c) // local calendar day, so time zones and leap years behave
}

private func label(_ d: Date) -> String {
    let f = DateFormatter(); f.dateFormat = "d MMMM yyyy"; f.locale = Locale(identifier: "en_NZ")
    return f.string(from: d)
}

/// Pure: what to show on [day]. Only "has the engine's earliest date arrived" and the elapsed fraction live here.
func makeEntry(json: [String: Any]?, on day: Date) -> CountdownEntry {
    let cal = Calendar.current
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
        CountdownEntry(date: Date(), kind: .pending, days: 248, dateLabel: "14 July 2027", progress: 0.62)
    }

    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : makeEntry(json: readSnapshot(), on: Date()))
    }

    /// One entry per calendar day for the next 14 days, so the number ticks over at midnight without waking the app;
    /// then WidgetKit asks again. The app also calls reloadAllTimelines whenever it pushes new data.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        let json = readSnapshot()
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        var entries: [CountdownEntry] = []
        for offset in 0..<14 {
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { continue }
            var e = makeEntry(json: json, on: day)
            e = CountdownEntry(date: offset == 0 ? Date() : day, kind: e.kind, days: e.days, dateLabel: e.dateLabel, progress: e.progress)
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

private func message(_ e: CountdownEntry) -> String {
    switch e.kind {
    case .eligible: return "Open the app for details."
    case .none: return "Open the app to review your trips."
    case .missing: return "Tap to add your residency date."
    case .pending: return e.progress >= 0.75 ? "Almost there. Keep going." : (e.progress >= 0.4 ? "Your journey is progressing." : "Your journey has begun.")
    }
}

private func url(_ e: CountdownEntry) -> URL {
    URL(string: e.kind == .missing ? "citizenshipnz://residency" : "citizenshipnz://dashboard")!
}

struct Ring: View {
    let progress: Double
    let color: Color
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.12), lineWidth: 8)
            Circle().trim(from: 0, to: CGFloat(progress))
                .stroke(color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct LogoTile: View {
    var size: CGFloat
    var body: some View {
        Image("kiwi")
            .resizable().scaledToFit()
            .padding(size * 0.14)
            .frame(width: size, height: size)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.25))
            .accessibilityLabel("CitizenshipNZ")
    }
}

struct SmallView: View {
    let e: CountdownEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Spacer(); LogoTile(size: 24) }
            Spacer(minLength: 0)
            switch e.kind {
            case .pending:
                Text("\(e.days)").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundColor(.white).minimumScaleFactor(0.6).lineLimit(1)
                Text(e.days == 1 ? "DAY LEFT" : "DAYS LEFT").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundColor(accent(e))
                if let d = e.dateLabel { Text(d).font(.system(size: 11)).foregroundColor(.white.opacity(0.7)).lineLimit(1) }
            case .eligible:
                Text("You're eligible!").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(.white).minimumScaleFactor(0.7)
                Text("OPEN THE APP").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundColor(mint)
            case .none:
                Text("No date yet").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(.white)
                Text("REVIEW TRIPS").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundColor(gold)
            case .missing:
                Text("Finish setup").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(.white)
                Text("TAP TO BEGIN").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundColor(periwinkle)
            }
        }
    }
}

struct MediumView: View {
    let e: CountdownEntry
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Ring(progress: e.progress, color: accent(e))
                VStack(spacing: 0) {
                    Text(e.kind == .pending ? "\(e.days)" : (e.kind == .eligible ? "\u{2713}" : (e.kind == .none ? "?" : "\u{2026}")))
                        .font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundColor(.white).minimumScaleFactor(0.6).lineLimit(1)
                    Text(e.kind == .pending ? (e.days == 1 ? "DAY LEFT" : "DAYS LEFT") : (e.kind == .eligible ? "ELIGIBLE" : (e.kind == .none ? "NO DATE" : "SET UP")))
                        .font(.system(size: 8, weight: .bold)).tracking(0.6).foregroundColor(accent(e))
                }
            }
            .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("YOUR CITIZENSHIP JOURNEY").font(.system(size: 10, weight: .bold)).tracking(0.8).foregroundColor(.white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    LogoTile(size: 22)
                }
                Text(e.kind == .pending ? "Remaining until eligibility" : (e.kind == .eligible ? "You're eligible!" : (e.kind == .none ? "No date found yet" : "Finish your setup")))
                    .font(.system(size: 14, weight: .bold)).foregroundColor(.white).lineLimit(2)
                if e.kind == .pending, let d = e.dateLabel {
                    Text("EXPECTED DATE").font(.system(size: 9, weight: .bold)).tracking(0.8).foregroundColor(.white.opacity(0.7)).padding(.top, 2)
                    Text(d).font(.system(size: 16, weight: .bold)).foregroundColor(.white).lineLimit(1)
                }
                Text(message(e)).font(.system(size: 11)).foregroundColor(.white.opacity(0.7)).lineLimit(2)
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
            .containerBackgroundIfAvailable(navy)
    }

    @ViewBuilder var content: some View {
        switch family {
        case .systemMedium, .systemLarge, .systemExtraLarge:
            MediumView(e: e).padding(14)
        default:
            if #available(iOSApplicationExtension 16.0, *), family == .accessoryRectangular {
                LockRectangularView(e: e)
            } else {
                SmallView(e: e).padding(14)
            }
        }
    }
}

extension View {
    /// iOS 17 requires containerBackground; earlier versions paint the background directly.
    @ViewBuilder func containerBackgroundIfAvailable(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(color, for: .widget)
        } else {
            self.background(color)
        }
    }
}

// MARK: - Widget

@main
struct CitizenshipWidget: Widget {
    let kind = "CitizenshipCountdown"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CountdownProvider()) { entry in
            CountdownWidgetView(e: entry)
        }
        .configurationDisplayName("Citizenship countdown")
        .description("Days left until your citizenship eligibility date.")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        if #available(iOSApplicationExtension 16.0, *) {
            return [.systemSmall, .systemMedium, .accessoryRectangular]
        }
        return [.systemSmall, .systemMedium]
    }
}
