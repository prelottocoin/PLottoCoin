import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if appState.isConnected || appState.bridge?.applicationKey != nil {
            mainEditor
                .task {
                    if !appState.isConnected { await appState.reconnect() }
                }
        } else {
            BridgeSetupView()
                .frame(minWidth: 520, minHeight: 580)
        }
    }

    private var mainEditor: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            ShowListView()
                .frame(minWidth: 180, idealWidth: 220)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            Task { await appState.reconnect() }
                        } label: {
                            Image(systemName: appState.isConnected
                                  ? "bolt.horizontal.circle.fill"
                                  : "bolt.horizontal.circle")
                                .foregroundStyle(appState.isConnected ? .green : .red)
                        }
                        .help(appState.isConnected ? "Connected to Bridge" : "Reconnect")
                    }
                    ToolbarItem {
                        Button {
                            appState.bridge = nil
                            appState.isConnected = false
                            appState.api = nil
                            appState.engine = nil
                        } label: {
                            Image(systemName: "escape")
                        }
                        .help("Disconnect from Bridge")
                    }
                }
        } detail: {
            if let show = Binding($appState.currentShow) {
                ShowEditorView(show: show)
            } else {
                emptyState
            }
        }
        .navigationTitle("Hue Light Show")
        .frame(minWidth: 900, minHeight: 500)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "theatermask.and.paintbrush")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text("No Show Selected")
                .font(.title2.bold())
            Text("Choose a show from the sidebar, or create a new one with the + button.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
    }
}
