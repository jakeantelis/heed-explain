import SwiftUI

/// Heed's "pause, look closer", drawn: the pause mark and one slow ring, like a single breath.
struct PauseBars: View {
    var gap: CGFloat
    var height: CGFloat
    var body: some View {
        HStack(spacing: gap) {
            ForEach(0..<2, id: \.self) { _ in Capsule().fill(Color(red: 0.271, green: 0.455, blue: 0.961)).frame(width: height * 0.28, height: height) }
        }
    }
}

/// Shown while Heed is looking, in place of a spinner. Holds still with Reduce Motion.
struct BreathRing: View {
    var reduceMotion: Bool
    @State private var out = false
    var body: some View {
        ZStack {
            Circle().stroke(Color(red: 0.271, green: 0.455, blue: 0.961), lineWidth: 1.5)
                .scaleEffect(out ? 1 : 0.55).opacity(out ? 0.1 : 0.9)
            PauseBars(gap: 3, height: 11)
        }
        .frame(width: 34, height: 34)
        .onAppear {
            guard !reduceMotion && !Motion.still else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { out = true }
        }
        .accessibilityElement().accessibilityLabel("Looking at it")
    }
}

/// After first-run setup: two bars meet, one ring widens, and the mark opens onto the first thing to do. A click skips it.
struct PauseIntro: View {
    var done: () -> Void
    @State private var together = false
    @State private var breathe = false
    @State private var open = false

    var body: some View {
        ZStack {
            Look.canvas
            Circle().stroke(Color(red: 0.271, green: 0.455, blue: 0.961), lineWidth: 2).frame(width: 96, height: 96)
                .scaleEffect(breathe ? 2.2 : 0.7).opacity(breathe ? 0 : (together ? 0.8 : 0))
            PauseBars(gap: together ? 12 : 90, height: 44)
                .opacity(together ? 1 : 0).scaleEffect(open ? 3.5 : 1)
        }
        .opacity(open ? 0 : 1)
        .contentShape(Rectangle()).onTapGesture(perform: done)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) { together = true }
            withAnimation(.easeOut(duration: 0.75).delay(0.3)) { breathe = true }
            withAnimation(.easeIn(duration: 0.3).delay(0.95)) { open = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { done() }
        }
    }
}
