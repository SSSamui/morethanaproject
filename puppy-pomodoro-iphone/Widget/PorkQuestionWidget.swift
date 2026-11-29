// Pork's question on the Lock Screen: you see it the moment you pick up the
// phone ("🐾 I feel… because…"). Tap it to open the diary box. It changes
// every hour, and it's the same question the diary box asks.

import SwiftUI
import WidgetKit

struct QuestionEntry: TimelineEntry {
    let date: Date
    let prompt: String
}

struct QuestionProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuestionEntry {
        QuestionEntry(date: Date(), prompt: "I feel… because…")
    }

    func getSnapshot(in context: Context, completion: @escaping (QuestionEntry) -> Void) {
        completion(QuestionEntry(date: Date(), prompt: DiaryLevel.prompt(at: Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuestionEntry>) -> Void) {
        let hour = Calendar.current.dateInterval(of: .hour, for: Date())?.start ?? Date()
        let entries = (0..<12).map { i -> QuestionEntry in
            let d = hour.addingTimeInterval(Double(i) * 3600)
            return QuestionEntry(date: d, prompt: DiaryLevel.prompt(at: d))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct PorkQuestionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PorkQuestion", provider: QuestionProvider()) { entry in
            QuestionView(entry: entry)
        }
        .configurationDisplayName("Pork's question")
        .description("Pork's diary question on your Lock Screen. Tap it to answer.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline, .systemSmall])
    }
}

struct QuestionView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuestionEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text("🐾 " + entry.prompt)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text("🐾 Pork asks").font(.caption2.bold())
                    Text(entry.prompt).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
                    Text("Tap to answer").font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Image("PorkWait").resizable().scaledToFit().frame(height: 44)
                    Text(entry.prompt).font(.headline).lineLimit(3).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    Text("✏️ Tap to answer").font(.caption.bold()).foregroundStyle(Color.porkFocus)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .readableOnPaper(family)
        .containerBackground(for: .widget) {
            if family == .systemSmall { Color.porkWall } else { Color.clear }
        }
        .widgetURL(URL(string: "puppypomodoro://write"))
    }
}
