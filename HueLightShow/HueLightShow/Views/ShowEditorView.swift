import SwiftUI

struct ShowEditorView: View {
    @Binding var show: LightShow
    @EnvironmentObject var appState: AppState

    var engine: LightShowEngine? { appState.engine }

    var body: some View {
        if let engine {
            VStack(spacing: 0) {
                // Toolbar
                editorToolbar

                Divider()

                // Main area: timeline + keyframe inspector
                HSplitView {
                    TimelineView(show: $show, engine: engine)
                        .frame(minWidth: 400)

                    KeyframeEditorView(show: $show)
                }

                Divider()

                // Transport
                PlaybackControlsView(engine: engine, show: show)
            }
            .navigationTitle(show.name)
            .navigationSubtitle("\(show.tracks.count) lights · \(Int(show.duration))s")
            .onChange(of: show) { _, new in
                appState.updateCurrentShow(new)
            }
        } else {
            ContentUnavailableView("No Bridge Connected",
                                   systemImage: "wifi.exclamationmark",
                                   description: Text("Connect to your Hue Bridge first."))
        }
    }

    // MARK: - Toolbar

    @State private var showAddLightSheet = false
    @State private var showExportSheet   = false

    private var editorToolbar: some View {
        HStack(spacing: 12) {
            // Show name
            TextField("Show name", text: $show.name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)

            Divider().frame(height: 20)

            // Duration
            HStack(spacing: 4) {
                Image(systemName: "clock").foregroundStyle(.secondary)
                TextField("Duration", value: $show.duration, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 56)
                    .multilineTextAlignment(.trailing)
                Text("s").foregroundStyle(.secondary)
            }

            Divider().frame(height: 20)

            // Add light track
            Button {
                showAddLightSheet = true
            } label: {
                Label("Add Light", systemImage: "plus.circle")
            }

            // Remove empty tracks
            Button {
                show.tracks.removeAll { $0.keyframes.isEmpty }
            } label: {
                Label("Clean", systemImage: "trash.slash")
            }
            .help("Remove tracks with no keyframes")

            Divider().frame(height: 20)

            // Preset patterns
            Menu {
                Button("Strobe All") { applyStrobe() }
                Button("Rainbow Chase") { applyRainbow() }
                Button("Breathing") { applyBreathing() }
                Button("Color Wave") { applyColorWave() }
            } label: {
                Label("Patterns", systemImage: "wand.and.stars")
            }

            Spacer()

            // Live preview toggle
            if let engine {
                Toggle("Live Preview", isOn: Binding(
                    get: { engine.isPlaying },
                    set: { if $0 { engine.load(show); engine.play() } else { engine.pause() } }
                ))
                .toggleStyle(.switch)
                .help("Send real-time updates to your lights as you edit")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Material.bar)
        .sheet(isPresented: $showAddLightSheet) {
            AddLightSheet(show: $show, isPresented: $showAddLightSheet)
        }
    }

    // MARK: - Pattern generators

    private func applyStrobe() {
        let beatDur = engine?.beatDuration ?? 0.5
        for ti in show.tracks.indices {
            show.tracks[ti].keyframes.removeAll()
            var t = 0.0
            var on = true
            while t <= show.duration {
                show.tracks[ti].keyframes.append(Keyframe(
                    time: t, color: .white, brightness: on ? 100 : 1,
                    isOn: on, transitionMs: 0, easing: .snap
                ))
                t += beatDur / 2
                on.toggle()
            }
        }
    }

    private func applyRainbow() {
        let colors: [HueCIEColor] = [.red, .init(x: 0.56, y: 0.42), .init(x: 0.43, y: 0.50),
                                     .green, .init(x: 0.15, y: 0.25), .blue, .init(x: 0.24, y: 0.12)]
        let stepDur = show.duration / Double(colors.count)
        for ti in show.tracks.indices {
            let offset = Double(ti) * stepDur / Double(max(show.tracks.count, 1))
            show.tracks[ti].keyframes.removeAll()
            for (ci, color) in colors.enumerated() {
                let t = (Double(ci) * stepDur + offset).truncatingRemainder(dividingBy: show.duration)
                show.tracks[ti].keyframes.append(Keyframe(
                    time: t, color: color, brightness: 100,
                    transitionMs: Int(stepDur * 800), easing: .easeInOut
                ))
            }
        }
    }

    private func applyBreathing() {
        for ti in show.tracks.indices {
            show.tracks[ti].keyframes.removeAll()
            let period = (engine?.beatDuration ?? 1.0) * 4
            var t = 0.0
            while t <= show.duration {
                show.tracks[ti].keyframes.append(Keyframe(
                    time: t, color: show.tracks[ti].keyframes.first?.color ?? .white,
                    brightness: 100, transitionMs: Int(period * 500), easing: .easeInOut
                ))
                show.tracks[ti].keyframes.append(Keyframe(
                    time: t + period / 2, color: show.tracks[ti].keyframes.first?.color ?? .white,
                    brightness: 5, transitionMs: Int(period * 500), easing: .easeInOut
                ))
                t += period
            }
        }
    }

    private func applyColorWave() {
        let colors: [HueCIEColor] = [.red, .blue, .green, .init(x: 0.56, y: 0.42)]
        let period = show.duration / Double(colors.count)
        for ti in show.tracks.indices {
            show.tracks[ti].keyframes.removeAll()
            let offset = Double(ti) / Double(max(show.tracks.count, 1)) * period
            for (ci, color) in colors.enumerated() {
                let t = Double(ci) * period + offset
                if t <= show.duration {
                    show.tracks[ti].keyframes.append(Keyframe(
                        time: t, color: color, brightness: 100,
                        transitionMs: Int(period * 900), easing: .easeInOut
                    ))
                }
            }
        }
    }
}

// MARK: - Add Light Sheet

private struct AddLightSheet: View {
    @Binding var show: LightShow
    @Binding var isPresented: Bool
    @EnvironmentObject var appState: AppState
    @State private var selected = Set<String>()

    private var availableLights: [HueLight] {
        let existing = Set(show.tracks.map { $0.lightId })
        return appState.lights.filter { !existing.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Lights to Show").font(.headline)

            if availableLights.isEmpty {
                Text("All available lights are already in this show.")
                    .foregroundStyle(.secondary)
            } else {
                List(availableLights, selection: $selected) { light in
                    HStack {
                        Circle()
                            .fill(light.color?.toColor() ?? .gray)
                            .frame(width: 12, height: 12)
                        Text(light.name)
                    }
                    .tag(light.id)
                }
                .frame(height: 200)
            }

            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Add Selected") {
                    for id in selected {
                        if let light = appState.lights.first(where: { $0.id == id }) {
                            let kf = Keyframe(time: 0, color: light.color ?? .white,
                                              brightness: 100, transitionMs: 400)
                            show.tracks.append(LightTrack(lightId: light.id,
                                                          lightName: light.name,
                                                          keyframes: [kf]))
                        }
                    }
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(selected.isEmpty)
                .keyboardShortcut(.return)
            }
        }
        .padding(24)
        .frame(width: 360)
    }
}
