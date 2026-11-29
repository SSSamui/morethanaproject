// "Where am I right now?": a simple curve (calm → trigger → rising → peak →
// coming down → drained → recovery). Tap the point where you are.
// Also: breathing with Pork (for Rising).

import SwiftUI

struct StageGraph: View {
    @Binding var selected: Stage?

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                let base = h * 0.70                     // the calm line
                let up = h * 0.62, down = h * 0.27      // how far above / below it
                let pos: (Stage) -> CGPoint = { st in
                    CGPoint(x: w * st.point.x, y: base - CGFloat(st.point.y) * (st.point.y >= 0 ? up : down / 0.35))
                }
                ZStack {
                    // the calm line
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: base))
                        p.addLine(to: CGPoint(x: w, y: base))
                    }
                    .stroke(Color.black.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    // the curve through the points
                    Path { p in
                        let pts = [CGPoint(x: 0, y: base)] + Stage.allCases.map(pos) + [CGPoint(x: w, y: base)]
                        p.move(to: pts[0])
                        for i in 1..<pts.count {
                            let a = pts[i - 1], b = pts[i]
                            let mid = (a.x + b.x) / 2
                            p.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
                        }
                    }
                    .stroke(Color(red: 0.13, green: 0.10, blue: 0.08), lineWidth: 2.5)
                    // the points
                    ForEach(Stage.allCases) { st in
                        let p = pos(st)
                        Button { selected = st } label: {
                            Text(st.dot)
                                .font(.system(size: selected == st ? 30 : 20))
                                .frame(width: 44, height: 44)
                                .background(selected == st ? Color.white : Color.clear, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .position(p)
                        .accessibilityLabel(st.name)
                    }
                }
            }
            .frame(height: 150)
            Text(selected.map { "\($0.dot) \($0.name)" } ?? "Where am I right now? Tap the curve.")
                .font(.headline)
        }
        .padding(10)
        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Breathe with Pork: in for 4, out for 6, for about a minute.
struct BreatheWithPork: View {
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            let phase = t.truncatingRemainder(dividingBy: 10)          // 4 s in, 6 s out
            let breathingIn = phase < 4
            let size = breathingIn ? 0.75 + 0.35 * (phase / 4) : 1.1 - 0.35 * ((phase - 4) / 6)
            let left = max(0, 60 - Int(t))
            VStack(spacing: 10) {
                Image("PorkSleep").resizable().scaledToFit()
                    .frame(height: 120)
                    .scaleEffect(size)
                Text(breathingIn ? "Breathe in… (4)" : "Breathe out… (6)")
                    .font(.title3.weight(.semibold))
                Text(left > 0 ? "\(left) s" : "Well done 🐾")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear { start = Date() }
    }
}
