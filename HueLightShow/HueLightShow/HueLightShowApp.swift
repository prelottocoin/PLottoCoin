import SwiftUI

@main
struct HueLightShowApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 1200, height: 700)
        .commands {
            // Replace default New to avoid confusion
            CommandGroup(replacing: .newItem) {
                Button("New Show…") {
                    appState.newShow()
                }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(!appState.isConnected)
            }

            CommandMenu("Playback") {
                Button("Play / Pause") {
                    if let engine = appState.engine, let show = appState.currentShow {
                        if engine.isPlaying { engine.pause() }
                        else { engine.load(show); engine.play() }
                    }
                }
                .keyboardShortcut(.space, modifiers: [])

                Button("Stop") {
                    appState.engine?.stop()
                }
                .keyboardShortcut(.space, modifiers: .shift)

                Divider()

                Button("Toggle Loop") {
                    appState.engine?.isLooping.toggle()
                }
                .keyboardShortcut("l", modifiers: .command)
            }

            CommandMenu("Bridge") {
                Button("Reconnect") {
                    Task { await appState.reconnect() }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button("Disconnect") {
                    appState.bridge = nil
                    appState.isConnected = false
                    appState.api    = nil
                    appState.engine = nil
                }
            }

            SidebarCommands()
        }
    }
}
