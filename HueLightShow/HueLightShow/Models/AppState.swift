import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {

    // MARK: - Bridge

    @Published var bridge: HueBridge? {
        didSet { persistBridge() }
    }
    @Published var isConnected = false
    @Published var connectionError: String?

    // MARK: - Lights / Rooms

    @Published var lights: [HueLight] = []
    @Published var rooms:  [HueRoom]  = []

    // MARK: - Shows

    @Published var savedShows: [LightShow] = []
    @Published var currentShow: LightShow?
    @Published var selectedKeyframeId: UUID?

    // MARK: - Services (set after successful auth)

    var api: HueAPIService?
    var engine: LightShowEngine?

    // MARK: - Init

    init() {
        loadPersistedBridge()
        loadShows()
    }

    // MARK: - Persistence

    private func persistBridge() {
        guard let bridge else {
            UserDefaults.standard.removeObject(forKey: "hueBridge")
            return
        }
        if let data = try? JSONEncoder().encode(bridge) {
            UserDefaults.standard.set(data, forKey: "hueBridge")
        }
    }

    private func loadPersistedBridge() {
        guard
            let data = UserDefaults.standard.data(forKey: "hueBridge"),
            let saved = try? JSONDecoder().decode(HueBridge.self, from: data),
            saved.applicationKey != nil
        else { return }
        bridge = saved
        api    = HueAPIService(bridge: saved)
        engine = LightShowEngine(api: api!)
    }

    func reconnect() async {
        guard let api else { return }
        do {
            lights = try await api.getLights()
            rooms  = try await api.getRooms()
            isConnected = true
            connectionError = nil
        } catch {
            connectionError = error.localizedDescription
        }
    }

    // MARK: - Shows persistence

    private func showsURL() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HueLightShow", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("shows.json")
    }

    func saveShows() {
        guard let data = try? JSONEncoder().encode(savedShows) else { return }
        try? data.write(to: showsURL())
    }

    private func loadShows() {
        guard
            let data = try? Data(contentsOf: showsURL()),
            let shows = try? JSONDecoder().decode([LightShow].self, from: data)
        else { return }
        savedShows = shows
    }

    // MARK: - Show management

    func newShow(name: String = "New Show") {
        var show = LightShow(name: name, duration: 60, tracks: [])
        for light in lights {
            let defaultKeyframe = Keyframe(
                time: 0,
                color: light.color ?? .white,
                brightness: light.brightness,
                transitionMs: 400
            )
            show.tracks.append(LightTrack(lightId: light.id, lightName: light.name, keyframes: [defaultKeyframe]))
        }
        savedShows.append(show)
        currentShow = show
        saveShows()
    }

    func deleteShow(_ show: LightShow) {
        savedShows.removeAll { $0.id == show.id }
        if currentShow?.id == show.id { currentShow = nil }
        saveShows()
    }

    func updateCurrentShow(_ show: LightShow) {
        currentShow = show
        if let idx = savedShows.firstIndex(where: { $0.id == show.id }) {
            savedShows[idx] = show
            saveShows()
        }
    }
}
