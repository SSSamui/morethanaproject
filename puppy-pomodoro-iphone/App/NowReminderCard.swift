// The big reminder as a sticky note: at the top of the diary box (every pick-up)
// and the Reminder tab. Sleeping time after 12 am, the activity you need to go
// to (from 1 hour before), or today's tasks. See Shared/NowReminder.swift.

import SwiftUI

struct NowReminderCard: View {
    var compact = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            let kind = NowReminder.at(ctx.date)
            VStack(alignment: .leading, spacing: 8) {
                Text(NowReminder.headline(kind))
                    .font(.system(compact ? .title3 : .title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(headlineColor(kind))
                Text(NowReminder.details(kind))
                    .font(compact ? .subheadline : .headline)
                    .foregroundStyle(Color.black.opacity(0.75))
            }
            .padding(compact ? 14 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background(kind), in: RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.18), radius: 5, x: 1, y: 3)
            .rotationEffect(.degrees(compact ? 0 : -1))
            .accessibilityElement(children: .combine)
        }
    }

    private func background(_ kind: NowReminder.Kind) -> Color {
        switch kind {
        case .sleep: return Color(red: 0.82, green: 0.80, blue: 0.96)            // lavender
        case .event: return Color(red: 1, green: 0.88, blue: 0.35)               // strong yellow
        case .rest: return Color(red: 0.80, green: 0.92, blue: 0.96)            // soft blue
        case .tasks, .nothing: return NoteColor.today                            // sticky-note yellow
        }
    }

    private func headlineColor(_ kind: NowReminder.Kind) -> Color {
        switch kind {
        case .sleep: return Color(red: 0.25, green: 0.20, blue: 0.50)
        case .event: return Color(red: 0.80, green: 0.15, blue: 0.12)
        case .rest: return Color(red: 0.12, green: 0.32, blue: 0.45)
        case .tasks, .nothing: return Color(red: 0.13, green: 0.10, blue: 0.08)
        }
    }
}
