import SwiftUI

struct ShowListView: View {
    @EnvironmentObject var appState: AppState
    @State private var newShowName = ""
    @State private var showingNewSheet = false

    var body: some View {
        List(selection: Binding(
            get: { appState.currentShow?.id },
            set: { id in
                appState.currentShow = appState.savedShows.first { $0.id == id }
                if let show = appState.currentShow {
                    appState.engine?.load(show)
                }
            }
        )) {
            Section("Shows") {
                ForEach(appState.savedShows) { show in
                    ShowRow(show: show)
                        .tag(show.id)
                        .contextMenu {
                            Button("Duplicate") { duplicate(show) }
                            Divider()
                            Button("Delete", role: .destructive) {
                                appState.deleteShow(show)
                            }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button(action: { showingNewSheet = true }) {
                    Label("New Show", systemImage: "plus")
                }
                .buttonStyle(.borderless)
                .padding(10)
                Spacer()
            }
        }
        .sheet(isPresented: $showingNewSheet) {
            NewShowSheet(isPresented: $showingNewSheet)
        }
    }

    private func duplicate(_ show: LightShow) {
        var copy = show
        copy.id   = UUID()
        copy.name = "\(show.name) Copy"
        appState.savedShows.append(copy)
        appState.currentShow = copy
        appState.saveShows()
    }
}

private struct ShowRow: View {
    let show: LightShow

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(show.name).fontWeight(.medium)
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.caption2)
                Text(formatDuration(show.duration))
                    .font(.caption)
                Text("·")
                    .font(.caption)
                Text("\(show.tracks.count) lights")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private func formatDuration(_ s: Double) -> String {
        let m = Int(s) / 60, sec = Int(s) % 60
        return String(format: "%d:%02d", m, sec)
    }
}

private struct NewShowSheet: View {
    @EnvironmentObject var appState: AppState
    @Binding var isPresented: Bool
    @State private var name = "New Show"
    @State private var duration: Double = 60

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("New Light Show").font(.headline)

            LabeledContent("Name") {
                TextField("Show name", text: $name)
                    .textFieldStyle(.roundedBorder)
            }
            LabeledContent("Duration") {
                HStack {
                    Slider(value: $duration, in: 10...600, step: 5)
                    Text(formatDuration(duration))
                        .monospacedDigit()
                        .frame(width: 48)
                }
            }

            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    appState.newShow(name: name)
                    if var show = appState.currentShow {
                        show.duration = duration
                        appState.updateCurrentShow(show)
                    }
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return)
            }
        }
        .padding(24)
        .frame(width: 380)
    }

    private func formatDuration(_ s: Double) -> String {
        let m = Int(s) / 60, sec = Int(s) % 60
        return String(format: "%d:%02d", m, sec)
    }
}
