import SwiftUI

// MARK: - Timeline constants

private enum TL {
    static let labelWidth: CGFloat  = 140
    static let rowHeight:  CGFloat  = 52
    static let rulerHeight: CGFloat = 24
    static let minPPSec:   CGFloat  = 60    // pixels per second (min zoom)
    static let maxPPSec:   CGFloat  = 600
    static let diamondSize: CGFloat = 10
}

// MARK: - TimelineView

struct TimelineView: View {
    @Binding var show: LightShow
    @EnvironmentObject var appState: AppState
    @ObservedObject var engine: LightShowEngine

    @State private var pxPerSec: CGFloat = 120
    @State private var scrollOffset: CGFloat = 0
    @GestureState private var magnifyDelta: CGFloat = 1

    private var totalWidth: CGFloat { CGFloat(show.duration) * pxPerSec }

    var body: some View {
        VStack(spacing: 0) {
            // Zoom toolbar
            HStack(spacing: 10) {
                Image(systemName: "minus.magnifyingglass")
                    .foregroundStyle(.secondary)
                Slider(value: $pxPerSec, in: TL.minPPSec...TL.maxPPSec)
                    .frame(width: 120)
                Image(systemName: "plus.magnifyingglass")
                    .foregroundStyle(.secondary)
                Divider().frame(height: 16)
                Text("Zoom \(Int(pxPerSec))px/s").font(.caption).foregroundStyle(.secondary)
                Spacer()
                // Beat grid toggle
                Toggle("Beat Grid", isOn: $showBeatGrid)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Material.bar)

            Divider()

            // Scrollable body
            ScrollViewReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    ZStack(alignment: .topLeading) {
                        // Track rows + ruler
                        VStack(spacing: 0) {
                            rulerRow
                            Divider()
                            ForEach($show.tracks) { $track in
                                TrackRow(
                                    track: $track,
                                    show: $show,
                                    pxPerSec: pxPerSec,
                                    engine: engine
                                )
                                Divider()
                            }
                            // Empty drop zone to extend canvas
                            Color.clear
                                .frame(width: totalWidth + TL.labelWidth, height: TL.rowHeight / 2)
                        }

                        // Playhead
                        playhead
                    }
                    .frame(width: totalWidth + TL.labelWidth)
                    .contentShape(Rectangle())
                }
                .onChange(of: engine.currentTime) { _, t in
                    let playX = CGFloat(t) * pxPerSec + TL.labelWidth
                    _ = proxy
                    scrollOffset = playX
                }
            }
        }
        .gesture(
            MagnifyGesture()
                .updating($magnifyDelta) { v, s, _ in s = v.magnification }
                .onEnded { v in
                    pxPerSec = (pxPerSec * v.magnification).clamped(to: TL.minPPSec...TL.maxPPSec)
                }
        )
    }

    @State private var showBeatGrid = true

    // MARK: - Ruler

    private var rulerRow: some View {
        HStack(spacing: 0) {
            // Label column header
            Text("Light")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: TL.labelWidth, alignment: .leading)
                .padding(.leading, 10)

            // Time markers
            Canvas { ctx, size in
                let step = rulerStep()
                var t: Double = 0
                while t <= show.duration + step {
                    let x = CGFloat(t) * pxPerSec
                    // Major tick
                    ctx.stroke(Path { p in
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: size.height))
                    }, with: .color(.secondary.opacity(0.4)), lineWidth: 1)

                    // Label
                    let label = formatTime(t)
                    ctx.draw(Text(label).font(.system(size: 9)).foregroundStyle(.secondary),
                             at: CGPoint(x: x + 2, y: 4), anchor: .topLeading)

                    // Beat markers between major ticks
                    if showBeatGrid {
                        let beatSec = engine.beatDuration
                        var bt = t + beatSec
                        while bt < t + step - 0.001 {
                            let bx = CGFloat(bt) * pxPerSec
                            ctx.stroke(Path { p in
                                p.move(to: CGPoint(x: bx, y: size.height * 0.6))
                                p.addLine(to: CGPoint(x: bx, y: size.height))
                            }, with: .color(.secondary.opacity(0.2)), lineWidth: 0.5)
                            bt += beatSec
                        }
                    }

                    t += step
                }
            }
            .frame(width: totalWidth, height: TL.rulerHeight)
        }
        .frame(height: TL.rulerHeight)
        .background(.regularMaterial)
    }

    // MARK: - Playhead

    private var playhead: some View {
        let x = CGFloat(engine.currentTime) * pxPerSec + TL.labelWidth
        return Rectangle()
            .fill(Color.accentColor)
            .frame(width: 2)
            .frame(maxHeight: .infinity)
            .offset(x: x)
            .allowsHitTesting(false)
    }

    // MARK: - Helpers

    private func rulerStep() -> Double {
        // Pick a nice interval based on zoom
        let candidates = [0.1, 0.25, 0.5, 1.0, 2.0, 5.0, 10.0, 30.0, 60.0]
        let minPxGap: CGFloat = 60
        for c in candidates {
            if CGFloat(c) * pxPerSec >= minPxGap { return c }
        }
        return 60
    }

    private func formatTime(_ t: Double) -> String {
        let m = Int(t) / 60, s = Int(t) % 60
        if m > 0 { return String(format: "%d:%02d", m, s) }
        return String(format: "%.1fs", t)
    }
}

// MARK: - Track row

private struct TrackRow: View {
    @Binding var track: LightTrack
    @Binding var show: LightShow
    let pxPerSec: CGFloat
    @ObservedObject var engine: LightShowEngine
    @EnvironmentObject var appState: AppState

    private var totalWidth: CGFloat { CGFloat(show.duration) * pxPerSec }

    var body: some View {
        HStack(spacing: 0) {
            // Label
            HStack(spacing: 6) {
                Circle()
                    .fill(track.keyframes.first?.color.toColor() ?? .gray)
                    .frame(width: 10, height: 10)
                Text(track.lightName)
                    .font(.system(size: 12))
                    .lineLimit(1)
                Spacer()
                // Mute / solo
                Button {
                    track.isEnabled.toggle()
                } label: {
                    Image(systemName: track.isEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.caption)
                        .foregroundStyle(track.isEnabled ? .primary : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .frame(width: TL.labelWidth, height: TL.rowHeight)
            .background(Material.sidebar)

            // Canvas for keyframes + color blocks
            Canvas { ctx, size in
                drawBlocks(ctx: ctx, size: size)
                drawKeyframeDiamonds(ctx: ctx, size: size)
            }
            .frame(width: totalWidth, height: TL.rowHeight)
            .background(track.isEnabled ? Color.clear : Color.gray.opacity(0.08))
            .contentShape(Rectangle())
            .onTapGesture { location in
                handleTap(at: location)
            }
        }
    }

    // MARK: - Drawing

    private func drawBlocks(ctx: GraphicsContext, size: CGSize) {
        let kf = track.sortedKeyframes
        guard kf.count >= 2 else {
            if let first = kf.first {
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(first.color.toColor(brightness: first.brightness / 100).opacity(0.35)))
            }
            return
        }

        for i in 0 ..< kf.count - 1 {
            let k0 = kf[i], k1 = kf[i + 1]
            let x0 = CGFloat(k0.time) * pxPerSec
            let x1 = CGFloat(k1.time) * pxPerSec
            let rect = CGRect(x: x0, y: 4, width: x1 - x0, height: size.height - 8)

            // Gradient between keyframe colors
            let c0 = k0.color.toColor(brightness: k0.brightness / 100)
            let c1 = k1.color.toColor(brightness: k1.brightness / 100)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 4),
                     with: .linearGradient(
                        Gradient(colors: [c0.opacity(0.6), c1.opacity(0.6)]),
                        startPoint: CGPoint(x: x0, y: 0),
                        endPoint: CGPoint(x: x1, y: 0)
                     ))
        }
    }

    private func drawKeyframeDiamonds(ctx: GraphicsContext, size: CGSize) {
        for kf in track.sortedKeyframes {
            let cx = CGFloat(kf.time) * pxPerSec
            let cy = size.height / 2
            let s  = TL.diamondSize

            var diamond = Path()
            diamond.move(to: CGPoint(x: cx, y: cy - s / 2))
            diamond.addLine(to: CGPoint(x: cx + s / 2, y: cy))
            diamond.addLine(to: CGPoint(x: cx, y: cy + s / 2))
            diamond.addLine(to: CGPoint(x: cx - s / 2, y: cy))
            diamond.closeSubpath()

            let isSelected = appState.selectedKeyframeId == kf.id
            ctx.fill(diamond, with: .color(isSelected ? .accentColor : kf.color.toColor()))
            ctx.stroke(diamond, with: .color(.white.opacity(0.8)), lineWidth: 1)
        }
    }

    // MARK: - Interaction

    private func handleTap(at point: CGPoint) {
        let tapTime = Double(point.x / pxPerSec)

        // Hit-test existing keyframes first (±8px)
        for kf in track.sortedKeyframes {
            let kfX = CGFloat(kf.time) * pxPerSec
            if abs(point.x - kfX) < 8 {
                appState.selectedKeyframeId = kf.id
                return
            }
        }

        // Double-tap area: add new keyframe
        let newKF = Keyframe(
            time: max(0, min(tapTime, show.duration)),
            color: interpolatedColor(at: tapTime),
            brightness: 100,
            transitionMs: 400
        )
        if let ti = show.tracks.firstIndex(where: { $0.id == track.id }) {
            show.tracks[ti].keyframes.append(newKF)
            appState.selectedKeyframeId = newKF.id
        }
    }

    private func interpolatedColor(at time: Double) -> HueCIEColor {
        track.state(at: time)?.color ?? .white
    }
}

// MARK: - Comparable clamping

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
