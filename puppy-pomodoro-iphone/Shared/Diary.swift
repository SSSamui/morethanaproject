// Pork's diary: one entry each time you pass the unlock check (a sentence,
// a photo, or "not now"). Stored in the App Group so the blocked-app buttons
// can add to it too; the app also keeps a readable copy in Files
// (see App/DiaryExport.swift).

import Foundation

struct DiaryEntry: Codable, Identifiable, Hashable {
    enum Kind: String, Codable { case text, photo, skip }

    var id = UUID()
    var started: Date            // when the check began (you picked up the phone)
    var saved: Date              // when you finished
    var kind: Kind
    var text = ""
    var mood: String?            // level 3: how you feel
    var photo: String?           // file name in the diary's Photos folder
    var prompt: String?          // the question Pork asked
    var level = 1
    var stage: Stage?            // where you were on the curve
}

/// Where you are on the curve (calm → trigger → rising → peak → coming down
/// → drained → recovery). Pork asks less the higher you are.
enum Stage: String, Codable, CaseIterable, Identifiable {
    case calm, trigger, rising, peak, comingDown, drained, recovery
    var id: String { rawValue }

    var name: String {
        switch self {
        case .calm: return "Calm"
        case .trigger: return "Trigger"
        case .rising: return "Rising"
        case .peak: return "Peak"
        case .comingDown: return "Coming down"
        case .drained: return "Drained"
        case .recovery: return "Recovery"
        }
    }

    var dot: String {
        switch self {
        case .calm: return "🟢"
        case .trigger: return "🟡"
        case .rising: return "🟠"
        case .peak: return "🔴"
        case .comingDown: return "🔵"
        case .drained: return "⚪"
        case .recovery: return "🌱"
        }
    }

    /// Where the point sits on the curve (x: 0…1 left to right, y: −0.35…1 up).
    var point: (x: Double, y: Double) {
        switch self {
        case .calm: return (0.05, 0)
        case .trigger: return (0.24, 0.10)
        case .rising: return (0.37, 0.58)
        case .peak: return (0.48, 1)
        case .comingDown: return (0.60, 0.42)
        case .drained: return (0.76, -0.32)
        case .recovery: return (0.95, 0)
        }
    }

    /// Too much to write now: no sentence needed, no tasks shown for a while.
    var isHard: Bool { self == .rising || self == .peak || self == .comingDown || self == .drained }

    /// What Pork says back.
    var pork: String {
        switch self {
        case .calm: return "Nice. Pork is happy and calm too 🐾"
        case .trigger: return "Something bugged you. Name it in a few words: it helps. 💧 Water, 🚶 a 1-minute walk, or 🐾 breathing with Pork can help too."
        case .rising: return "No writing needed. Breathe with Pork for a minute."
        case .peak: return "Pork is here 🐾 Nothing to do. Pork won't ask again for 30 minutes."
        case .comingDown: return "You're coming down. Good. No tasks for now."
        case .drained: return "It's okay to rest. Water, something to eat, lie down. No tasks for an hour."
        case .recovery: return "Welcome back 🐾 When you're ready: what started it, and what helped?"
        }
    }

    /// The question when you're calm enough to write.
    var prompt: String? {
        switch self {
        case .trigger: return "What just happened?"
        case .recovery: return "What started it? What helped?"
        default: return nil
        }
    }
}

struct DiaryDay: Identifiable, Hashable {
    let day: String              // "2026-11-26"
    let date: Date
    let entries: [DiaryEntry]    // newest first
    var id: String { day }
}

enum Diary {
    private static var root: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: PorkGroup.id)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Diary", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var file: URL { root.appendingPathComponent("diary.json") }

    static var photos: URL {
        let dir = root.appendingPathComponent("Photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func photoURL(_ name: String) -> URL { photos.appendingPathComponent(name) }

    /// Every entry, oldest first.
    static func all() -> [DiaryEntry] {
        var out: [DiaryEntry] = []
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: nil) { url in
            if let data = try? Data(contentsOf: url),
               let list = try? decoder.decode([DiaryEntry].self, from: data) { out = list }
        }
        return out
    }

    static func add(_ entry: DiaryEntry) {
        NSFileCoordinator().coordinate(writingItemAt: file, options: [], error: nil) { url in
            var list: [DiaryEntry] = []
            if let data = try? Data(contentsOf: url),
               let old = try? decoder.decode([DiaryEntry].self, from: data) { list = old }
            list.append(entry)
            if let data = try? encoder.encode(list) { try? data.write(to: url, options: .atomic) }
        }
        PorkGroup.defaults.set(Date(), forKey: "diaryChanged")
    }

    /// Saves a JPEG and returns its file name.
    static func savePhoto(_ jpeg: Data, at date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let name = f.string(from: date) + ".jpg"
        try? jpeg.write(to: photoURL(name), options: .atomic)
        return name
    }

    /// Entries grouped by day, newest day first.
    static func days(_ entries: [DiaryEntry] = all(), calendar: Calendar = .current) -> [DiaryDay] {
        let groups = Dictionary(grouping: entries) { Days.key($0.started, calendar: calendar) }
        return groups.map { key, list in
            DiaryDay(day: key, date: calendar.startOfDay(for: list[0].started),
                     entries: list.sorted { $0.started > $1.started })
        }
        .sorted { $0.day > $1.day }
    }

    /// Days you wrote something (not just "not now") in the last 7 days, today included.
    static func daysWritten(lastWeek entries: [DiaryEntry], now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        let keys = Set(entries.filter { $0.kind != .skip && $0.started >= start }.map { Days.key($0.started, calendar: calendar) })
        return keys.count
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

/// What Pork asks, by level. Move up a level in Settings when it feels easy.
enum DiaryLevel {
    static let all = [1, 2, 3, 4]

    static func title(_ level: Int) -> String {
        switch level {
        case 2: return "One sentence"
        case 3: return "How you feel + one sentence"
        case 4: return "A short paragraph"
        default: return "A photo or one sentence"
        }
    }

    /// The short line on Pork's blocked-app screen.
    static func ask(_ level: Int) -> String {
        switch level {
        case 2: return "Write Pork one sentence."
        case 3: return "Tell Pork how you feel, in one sentence."
        case 4: return "Write Pork a few sentences."
        default: return "Take a photo or write Pork one sentence."
        }
    }

    /// Level 4 wants about 3 sentences.
    static let paragraphWords = 20

    static func words(_ text: String) -> Int {
        text.split { $0 == " " || $0 == "\n" }.count
    }

    /// Anything counts, even "ok". Only level 4 asks for a bit more.
    static func isEnough(_ text: String, level: Int) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return false }
        return level < 4 || words(t) >= paragraphWords
    }

    static let feelings = ["😄 great", "🙂 good", "😐 okay", "😴 tired", "😟 worried", "😤 annoyed", "😢 sad"]

    /// Feelings first: 3 of every 4 questions are about how you feel.
    static let feelingPrompts = [
        "I feel… because…",
        "Right now I feel… because…",
        "Something that made me feel good today…",
        "I'm feeling… and what I need is…",
        "My energy is… because…",
        "Something that's bugging me a little…",
        "Today I'm grateful for…",
        "I'm proud that…",
        "What's worrying me right now…",
        "Something I wish someone knew right now…",
        "I felt… when…",
        "The best part of today so far…"
    ]
    static let otherPrompts = [
        "What are you about to do?",
        "What's one small win from today?",
        "Where are you right now?",
        "What would make the next hour good?"
    ]
    static var prompts: [String] {
        var out: [String] = []
        for (i, p) in feelingPrompts.enumerated() {
            out.append(p)
            if i % 3 == 2 { out.append(otherPrompts[(i / 3) % otherPrompts.count]) }
        }
        return out
    }

    /// The question for this hour (the same one on the Lock Screen widget and in the diary box).
    static func prompt(at date: Date) -> String { prompt(Int(date.timeIntervalSince1970 / 3600)) }

    /// "😴 tired" → "I feel tired because "
    static func starter(_ feeling: String) -> String {
        let word = feeling.split(separator: " ").dropFirst().joined(separator: " ")
        return "I feel \(word) because "
    }

    static func prompt(_ seed: Int) -> String { prompts[abs(seed) % prompts.count] }
}
