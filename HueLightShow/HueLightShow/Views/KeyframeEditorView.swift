import SwiftUI

struct KeyframeEditorView: View {
    @Binding var show: LightShow
    @EnvironmentObject var appState: AppState

    var selectedId: UUID? { appState.selectedKeyframeId }

    private var binding: Binding<Keyframe>? {
        for ti in show.tracks.indices {
            for ki in show.tracks[ti].keyframes.indices {
                if show.tracks[ti].keyframes[ki].id == selectedId {
                    return $show.tracks[ti].keyframes[ki]
                }
            }
        }
        return nil
    }

    var body: some View {
        Group {
            if let kf = binding {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Keyframe").font(.headline)

                        // Time
                        LabeledContent("Time") {
                            HStack {
                                TextField("", value: kf.time, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                Stepper("", value: kf.time, in: 0...9999, step: 0.1)
                                    .labelsHidden()
                                Text("s").foregroundStyle(.secondary)
                            }
                        }

                        // On/Off
                        LabeledContent("Power") {
                            Toggle("On", isOn: kf.isOn)
                        }

                        // Brightness
                        LabeledContent("Brightness") {
                            HStack {
                                Slider(value: kf.brightness, in: 1...100)
                                Text("\(Int(kf.brightness.wrappedValue))%")
                                    .frame(width: 36)
                                    .monospacedDigit()
                            }
                        }

                        // Color
                        LabeledContent("Color") {
                            ColorPicker("", selection: Binding(
                                get: { kf.wrappedValue.color.toColor(brightness: kf.wrappedValue.brightness / 100) },
                                set: { kf.color.wrappedValue = HueCIEColor.from($0) }
                            ))
                            .labelsHidden()
                        }

                        // Color preview swatch
                        RoundedRectangle(cornerRadius: 8)
                            .fill(kf.wrappedValue.color.toColor(brightness: kf.wrappedValue.brightness / 100))
                            .frame(height: 44)
                            .shadow(radius: 2)

                        Divider()

                        // Transition
                        LabeledContent("Transition") {
                            HStack {
                                TextField("", value: kf.transitionMs, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                Text("ms").foregroundStyle(.secondary)
                            }
                        }

                        // Easing
                        LabeledContent("Easing") {
                            Picker("", selection: kf.easing) {
                                ForEach(EasingType.allCases) { e in
                                    Text(e.label).tag(e)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }

                        Divider()

                        // Quick presets
                        Text("Color Presets").font(.subheadline).foregroundStyle(.secondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                            ForEach(colorPresets, id: \.name) { preset in
                                Button {
                                    kf.color.wrappedValue = preset.color
                                } label: {
                                    VStack(spacing: 4) {
                                        Circle()
                                            .fill(preset.color.toColor())
                                            .frame(width: 32, height: 32)
                                            .shadow(radius: 2)
                                        Text(preset.name)
                                            .font(.caption2)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // Delete button
                        Divider()
                        Button("Delete Keyframe", role: .destructive) {
                            deleteSelected()
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(16)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "diamond").font(.system(size: 36))
                        .foregroundStyle(.secondary)
                    Text("Select a keyframe to edit")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 220)
        .background(.regularMaterial)
    }

    private func deleteSelected() {
        guard let id = selectedId else { return }
        for ti in show.tracks.indices {
            show.tracks[ti].keyframes.removeAll { $0.id == id }
        }
        appState.selectedKeyframeId = nil
    }
}

// MARK: - Color presets

private struct ColorPreset {
    let name: String
    let color: HueCIEColor
}

private let colorPresets: [ColorPreset] = [
    .init(name: "Red",    color: .init(x: 0.6750, y: 0.3220)),
    .init(name: "Orange", color: .init(x: 0.5614, y: 0.4156)),
    .init(name: "Yellow", color: .init(x: 0.4292, y: 0.5031)),
    .init(name: "Green",  color: .init(x: 0.1700, y: 0.7000)),
    .init(name: "Cyan",   color: .init(x: 0.1530, y: 0.2480)),
    .init(name: "Blue",   color: .init(x: 0.1380, y: 0.0800)),
    .init(name: "Purple", color: .init(x: 0.2420, y: 0.1200)),
    .init(name: "Pink",   color: .init(x: 0.3800, y: 0.1600)),
    .init(name: "White",  color: .init(x: 0.3127, y: 0.3290)),
    .init(name: "Warm",   color: .init(x: 0.4600, y: 0.4100)),
    .init(name: "Cool",   color: .init(x: 0.2600, y: 0.2700)),
    .init(name: "Disco",  color: .init(x: 0.3600, y: 0.1500)),
]
