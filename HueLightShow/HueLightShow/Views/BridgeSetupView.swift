import SwiftUI

struct BridgeSetupView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var discovery = BridgeDiscoveryService()

    @State private var selectedBridge: HueBridge?
    @State private var manualIP = ""
    @State private var phase: Phase = .idle

    enum Phase { case idle, waiting, success, failed(String) }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "lightbulb.led.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.yellow, .orange)
                Text("Hue Light Show")
                    .font(.largeTitle.bold())
                Text("Connect to your Philips Hue Bridge to get started.")
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 48)
            .padding(.bottom, 32)

            // Discovered list
            GroupBox {
                if discovery.isSearching && discovery.discovered.isEmpty {
                    HStack {
                        ProgressView()
                        Text("Searching on local network…").foregroundStyle(.secondary)
                    }
                    .padding(8)
                } else if discovery.discovered.isEmpty {
                    Text("No bridges found automatically.")
                        .foregroundStyle(.secondary)
                        .padding(8)
                } else {
                    ForEach(discovery.discovered) { bridge in
                        BridgeRow(
                            bridge: bridge,
                            isSelected: selectedBridge?.id == bridge.id
                        )
                        .onTapGesture { selectedBridge = bridge }
                    }
                }
            } label: {
                Label("Discovered Bridges", systemImage: "network")
            }
            .padding(.horizontal, 40)

            // Manual entry
            GroupBox {
                HStack {
                    Image(systemName: "wifi.router")
                        .foregroundStyle(.secondary)
                    TextField("192.168.x.x", text: $manualIP)
                        .textFieldStyle(.roundedBorder)
                    Button("Use") {
                        let b = HueBridge(id: UUID().uuidString,
                                          internalIpAddress: manualIP,
                                          port: 443)
                        selectedBridge = b
                    }
                    .disabled(manualIP.isEmpty)
                }
                .padding(4)
            } label: {
                Label("Manual IP Address", systemImage: "keyboard")
            }
            .padding(.horizontal, 40)
            .padding(.top, 12)

            // Status feedback
            Group {
                switch phase {
                case .idle:
                    EmptyView()
                case .waiting:
                    HStack(spacing: 10) {
                        ProgressView()
                        VStack(alignment: .leading) {
                            Text("Press the button on your Hue Bridge now")
                                .fontWeight(.medium)
                            Text("Waiting up to 30 seconds…")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                case .success:
                    Label("Connected!", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                case .failed(let msg):
                    Label(msg, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.top, 16)
            .animation(.easeInOut, value: phase == .idle)

            Spacer()

            // Actions
            HStack(spacing: 16) {
                Button("Search Again") {
                    Task { await discovery.search() }
                }
                .buttonStyle(.bordered)

                Button("Pair & Connect") {
                    Task { await doPairing() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedBridge == nil || phase == .waiting)
                .keyboardShortcut(.return)
            }
            .padding(.bottom, 40)
        }
        .frame(maxWidth: 520)
        .task { await discovery.search() }
    }

    private func doPairing() async {
        guard var bridge = selectedBridge else { return }
        phase = .waiting

        let api = HueAPIService(bridge: bridge)
        do {
            let (username, clientkey) = try await api.pair()
            bridge.applicationKey = username
            bridge.clientKey      = clientkey

            let authedAPI = HueAPIService(bridge: bridge)
            let lights = try await authedAPI.getLights()
            let rooms  = try await authedAPI.getRooms()

            appState.bridge     = bridge
            appState.api        = authedAPI
            appState.engine     = LightShowEngine(api: authedAPI)
            appState.lights     = lights
            appState.rooms      = rooms
            appState.isConnected = true

            phase = .success
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

private struct BridgeRow: View {
    let bridge: HueBridge
    let isSelected: Bool

    var body: some View {
        HStack {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isSelected ? .accentColor : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(bridge.name ?? "Hue Bridge")
                    .fontWeight(.medium)
                Text(bridge.internalIpAddress)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isSelected {
                Text("Selected")
                    .font(.caption)
                    .padding(4)
                    .background(.accent.opacity(0.15), in: Capsule())
                    .foregroundStyle(.accentColor)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(isSelected ? Color.accentColor.opacity(0.08) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}
