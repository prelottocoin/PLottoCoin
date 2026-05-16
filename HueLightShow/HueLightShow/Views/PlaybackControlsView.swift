import SwiftUI

struct PlaybackControlsView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject var engine: LightShowEngine
    let show: LightShow

    var body: some View {
        HStack(spacing: 0) {
            // Timecode
            Text(engine.timecodeString(for: engine.currentTime))
                .font(.system(.body, design: .monospaced))
                .padding(.horizontal, 14)

            Divider().frame(height: 24)

            // Transport
            Group {
                Button(action: { engine.stop() }) {
                    Image(systemName: "stop.fill")
                }
                .keyboardShortcut(.space, modifiers: [.shift])

                Button(action: togglePlay) {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                }
                .keyboardShortcut(.space, modifiers: [])

                Toggle(isOn: $engine.isLooping) {
                    Image(systemName: "repeat")
                }
                .toggleStyle(.button)
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 6)

            Divider().frame(height: 24)

            // Scrub bar
            Slider(
                value: Binding(
                    get: { engine.currentTime },
                    set: { engine.seek(to: $0) }
                ),
                in: 0...max(show.duration, 1)
            )
            .padding(.horizontal, 12)

            // Duration
            Text(engine.timecodeString(for: show.duration))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.trailing, 14)

            Divider().frame(height: 24)

            // BPM
            HStack(spacing: 4) {
                Image(systemName: "metronome").foregroundStyle(.secondary)
                TextField("BPM", value: $engine.bpm, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 52)
                Stepper("", value: $engine.bpm, in: 40...300, step: 1)
                    .labelsHidden()
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 36)
        .background(Material.bar)
    }

    private func togglePlay() {
        if engine.isPlaying {
            engine.pause()
        } else {
            engine.load(show)
            engine.play()
        }
    }
}
