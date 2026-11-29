// "Pork's tracker": how many times you picked up the phone today, how many
// you wrote about, your diary days this week, and time on your projects.
// (Apple doesn't let widgets show Screen Time's minutes per app; those are
// in the app's Tracker tab. Tapping the widget opens it.)

import SwiftUI
import WidgetKit

struct TrackerEntry: TimelineEntry {
    let date: Date
    var pickUps = 0
    var written = 0
    var skipped = 0
    var last: DiaryEntry?
    var weekDays = 0
    var projects: [(title: String, seconds: TimeInterval)] = []
    var focusSessions = 0

    static func now(_ date: Date = Date()) -> TrackerEntry {
        let all = Diary.all()
        let today = all.filter { Calendar.current.isDateInToday($0.started) }
        var e = TrackerEntry(date: date)
        e.pickUps = today.count
        e.skipped = today.filter { $0.kind == .skip }.count
        e.written = today.count - e.skipped
        e.last = today.filter { $0.kind != .skip }.max { $0.started < $1.started }
        e.weekDays = Diary.daysWritten(lastWeek: all, now: date)
        e.projects = ProjectTime.list().prefix(3).map { (title: $0.title, seconds: $0.seconds) }
        e.focusSessions = PorkStore.load().sessions
        return e
    }
}

struct TrackerProvider: TimelineProvider {
    func placeholder(in context: Context) -> TrackerEntry {
        var e = TrackerEntry(date: Date())
        e.pickUps = 12; e.written = 9; e.skipped = 3; e.weekDays = 5
        return e
    }
    func getSnapshot(in context: Context, completion: @escaping (TrackerEntry) -> Void) {
        completion(TrackerEntry.now())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TrackerEntry>) -> Void) {
        completion(Timeline(entries: [TrackerEntry.now()], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct PorkTrackerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PorkTracker", provider: TrackerProvider()) { entry in
            TrackerWidgetView(entry: entry)
        }
        .configurationDisplayName("Pork's tracker")
        .description("Pick-ups today, what you wrote, your diary days this week, and time on your projects.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct TrackerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TrackerEntry

    private let red = Color(red: 0.80, green: 0.18, blue: 0.14)
    private let green = Color(red: 0.13, green: 0.52, blue: 0.25)

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text("📱 \(entry.pickUps) pick-ups · ✏️ \(entry.written)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text("📱 \(entry.pickUps) pick-ups today").font(.headline)
                    Text("✏️ \(entry.written) written · ⏭ \(entry.skipped) skipped").font(.caption)
                    Text("🐾 \(entry.weekDays) of 7 days").font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .systemMedium:
                HStack(alignment: .top, spacing: 14) {
                    today
                    VStack(alignment: .leading, spacing: 5) {
                        if entry.projects.isEmpty {
                            if let last = entry.last, !last.text.isEmpty {
                                Text("Last at \(Dur.clock(last.started))").font(.caption.bold())
                                Text("“\(last.text)”").font(.caption).lineLimit(4)
                            } else {
                                Text("⏱ Projects").font(.caption.bold())
                                Text("Tap ▶︎ Focus on a to-do to count its time.").font(.caption)
                            }
                        } else {
                            Text("⏱ Projects").font(.caption.bold())
                            ForEach(Array(entry.projects.enumerated()), id: \.offset) { _, p in
                                HStack {
                                    Text(p.title).font(.caption).lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text(Dur.text(p.seconds)).font(.caption.bold()).foregroundStyle(green)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            default:
                today
            }
        }
        .readableOnPaper(family)
        .containerBackground(for: .widget) {
            if family.isLockScreen { Color.clear } else { Color.porkWall }
        }
        .widgetURL(URL(string: "puppypomodoro://tracker"))
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("📱 Pick-ups today").font(.caption.bold())
            Text("\(entry.pickUps)").font(.system(size: 40, weight: .heavy, design: .rounded))
            Text("✏️ \(entry.written) written").font(.caption.bold()).foregroundStyle(green)
            if entry.skipped > 0 {
                Text("⏭ \(entry.skipped) skipped").font(.caption).foregroundStyle(red)
            }
            Spacer(minLength: 0)
            Text("🐾 \(entry.weekDays) of 7 days").font(.caption.bold())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
