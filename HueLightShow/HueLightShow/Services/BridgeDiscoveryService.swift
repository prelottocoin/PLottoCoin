import Foundation
import Network

@MainActor
final class BridgeDiscoveryService: ObservableObject {
    @Published var discovered: [HueBridge] = []
    @Published var isSearching = false
    @Published var error: String?

    private var mdnsBrowser: NWBrowser?

    func search() async {
        isSearching = true
        discovered  = []
        error       = nil

        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.searchCloud() }
        }
        startMDNS()
    }

    func stop() {
        mdnsBrowser?.cancel()
        mdnsBrowser = nil
        isSearching = false
    }

    // MARK: - Cloud discovery (Hue portal)

    private func searchCloud() async {
        guard let url = URL(string: "https://discovery.meethue.com/") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let list = try JSONDecoder().decode([CloudEntry].self, from: data)
            for entry in list {
                let b = HueBridge(id: entry.id, internalIpAddress: entry.internalipaddress, port: entry.port ?? 443)
                if !discovered.contains(where: { $0.id == b.id }) {
                    discovered.append(b)
                }
            }
        } catch {
            self.error = "Cloud discovery: \(error.localizedDescription)"
        }
    }

    // MARK: - mDNS / Bonjour

    private func startMDNS() {
        let desc = NWBrowser.Descriptor.bonjourWithTXTRecord(type: "_hue._tcp", domain: nil)
        mdnsBrowser = NWBrowser(for: desc, using: .tcp)
        mdnsBrowser?.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in
                for result in results {
                    if case let .service(name, _, _, _) = result.endpoint {
                        // Resolve the service endpoint to an IP
                        _ = name   // resolved via NWConnection if needed
                    }
                }
            }
        }
        mdnsBrowser?.start(queue: .main)
    }

    private struct CloudEntry: Decodable {
        let id: String
        let internalipaddress: String
        let port: Int?
    }
}
