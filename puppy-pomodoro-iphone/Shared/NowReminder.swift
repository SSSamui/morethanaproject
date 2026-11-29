// The big reminder you see when you pick up the phone (on Pork's screen, at
// the top of the diary box, in the Reminder tab and on the plan widget):
// - 12 am to 6 am: "🌙 It's sleeping time";
// - an activity on now or starting within the hour: the activity, where, and
//   how long until it starts (you also get a notification 15 minutes before);
// - after a hard moment (Rising, Peak, Coming down, Drained): rest, no tasks;
// - otherwise: today's tasks.

import Foundation

enum NowReminder {
    enum Kind {
        case sleep
        case event(PlanCache.Event, minutesUntil: Int?)   // nil: on now
        case tasks([PlanCache.Item])
        case rest              // after a hard moment: no tasks for a while
        case nothing
    }

    static let sleepUntilHour = 6      // 12 am – 6 am is sleeping time
    static let eventAheadMinutes = 60  // show an activity from 1 hour before

    static func at(_ now: Date = Date(), plan: PlanCache = .load(), calendar: Calendar = .current) -> Kind {
        if calendar.component(.hour, from: now) < sleepUntilHour { return .sleep }
        var events = plan.events ?? []
        if events.isEmpty, let t = plan.eventTitle, let s = plan.eventStart, let e = plan.eventEnd {
            events = [PlanCache.Event(title: t, start: s, end: e, location: nil)]
        }
        let soon = now.addingTimeInterval(TimeInterval(eventAheadMinutes * 60))
        if let e = events.filter({ $0.end > now && $0.start <= soon }).min(by: { $0.start < $1.start }) {
            let mins = e.start > now ? Int(ceil(e.start.timeIntervalSince(now) / 60)) : nil
            return .event(e, minutesUntil: mins)
        }
        if let rest = Gate.restUntil, rest > now { return .rest }
        let tasks = plan.today ?? Array(plan.items.prefix(3))
        return tasks.isEmpty ? .nothing : .tasks(tasks)
    }

    /// The big line: "🌙 It's sleeping time", "📅 Office hour in 12 min",
    /// "📝 Today: 3 things".
    static func headline(_ kind: Kind) -> String {
        switch kind {
        case .sleep: return "🌙 It's sleeping time"
        case .event(let e, let mins):
            return mins.map { "📅 \(e.title) in \($0) min" } ?? "📅 Now: \(e.title)"
        case .tasks(let items): return "📝 Today: \(items.count) thing\(items.count == 1 ? "" : "s") to do"
        case .rest: return "🛋️ Rest time"
        case .nothing: return "🐾 Nothing waiting today"
        }
    }

    /// The details under it.
    static func details(_ kind: Kind) -> String {
        switch kind {
        case .sleep:
            return "Pork is asleep 💤 Put the phone down and go to bed."
        case .event(let e, _):
            let time = "\(Dur.clock(e.start)) – \(Dur.clock(e.end))"
            return e.location.map { "\(time) · 📍 \($0)" } ?? time
        case .tasks(let items):
            return items.prefix(4).map { "• " + $0.title + ($0.tag.contains("late") ? " (late)" : "") }.joined(separator: "\n")
        case .rest:
            return "No tasks for now. Water, something to eat, lie down. Pork is with you 🐾"
        case .nothing:
            return "Pork is proud of you."
        }
    }

    /// When the reminder changes by itself (for widget timelines).
    static func changes(_ plan: PlanCache, now: Date = Date(), calendar: Calendar = .current) -> [Date] {
        var out: [Date] = []
        for e in plan.events ?? [] {
            out += [e.start.addingTimeInterval(-TimeInterval(eventAheadMinutes * 60)), e.start, e.end]
        }
        let midnight = calendar.startOfDay(for: now).addingTimeInterval(24 * 3600)
        out += [midnight, midnight.addingTimeInterval(TimeInterval(sleepUntilHour * 3600)),
                calendar.startOfDay(for: now).addingTimeInterval(TimeInterval(sleepUntilHour * 3600))]
        return out.filter { $0 > now && $0 < now.addingTimeInterval(24 * 3600) }
    }
}
