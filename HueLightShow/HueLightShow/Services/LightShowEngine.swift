import Foundation
import Combine

@MainActor
final class LightShowEngine: ObservableObject {

    // MARK: - Public state

    @Published var isPlaying = false
    @Published var currentTime: Double = 0   // seconds
    @Published var isLooping = false
    @Published var bpm: Double = 120

    // MARK: - Private

    private weak var api: HueAPIService?
    private var show: LightShow?
    private var timer: Timer?
    private var epoch: Date?

    private let updateHz: Double = 20        // target frames / second
    private var updateInterval: Double { 1.0 / updateHz }

    // De-bounce: only send API command when a value actually changed
    private var lastState: [String: SentState] = [:]
    private let threshold = 0.5             // brightness delta before resend

    private struct SentState {
        var brightness: Double
        var x: Double, y: Double
        var isOn: Bool
    }

    // MARK: - Init

    init(api: HueAPIService) {
        self.api = api
    }

    // MARK: - Controls

    func load(_ show: LightShow) {
        stop()
        self.show = show
        currentTime = 0
        lastState = [:]
    }

    func play() {
        guard show != nil, !isPlaying else { return }
        isPlaying = true
        epoch = Date().addingTimeInterval(-currentTime)
        timer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.tick() }
        }
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        isPlaying = false
    }

    func stop() {
        pause()
        currentTime = 0
    }

    func seek(to t: Double) {
        currentTime = max(0, t)
        if isPlaying { epoch = Date().addingTimeInterval(-currentTime) }
    }

    // MARK: - Tick

    private func tick() async {
        guard let show, let epoch else { return }

        currentTime = Date().timeIntervalSince(epoch)

        if currentTime >= show.duration {
            if isLooping {
                self.epoch = Date()
                currentTime = 0
                lastState = [:]
            } else {
                stop()
                return
            }
        }

        await pushLightUpdates(show: show, at: currentTime)
    }

    private func pushLightUpdates(show: LightShow, at t: Double) async {
        guard let api else { return }

        let activeTracks: [LightTrack]
        let hasSolo = show.tracks.contains { $0.isSolo }
        if hasSolo {
            activeTracks = show.tracks.filter { $0.isSolo }
        } else {
            activeTracks = show.tracks.filter { $0.isEnabled }
        }

        await withTaskGroup(of: Void.self) { group in
            for track in activeTracks {
                guard let state = track.state(at: t) else { continue }
                let lid = track.lightId

                let prev = lastState[lid]
                let bDelta = abs((prev?.brightness ?? -999) - state.brightness)
                let cDelta = abs((prev?.x ?? -999) - state.color.x) + abs((prev?.y ?? -999) - state.color.y)
                let onChanged = prev?.isOn != state.isOn

                guard bDelta > threshold || cDelta > 0.005 || onChanged || prev == nil else { continue }

                lastState[lid] = SentState(brightness: state.brightness,
                                           x: state.color.x, y: state.color.y,
                                           isOn: state.isOn)

                let transMs = Int(updateInterval * 1000 * 1.5)  // slight overlap for smooth interpolation

                group.addTask {
                    try? await api.setLight(
                        id: lid,
                        on: state.isOn,
                        brightness: state.brightness,
                        color: state.color,
                        transitionMs: transMs
                    )
                }
            }
        }
    }

    // MARK: - BPM helpers

    var beatDuration: Double { 60.0 / bpm }

    func snapToBeat(_ time: Double) -> Double {
        (time / beatDuration).rounded() * beatDuration
    }

    func timecodeString(for t: Double) -> String {
        let mins = Int(t) / 60
        let secs = Int(t) % 60
        let millis = Int((t - Double(Int(t))) * 100)
        return String(format: "%02d:%02d.%02d", mins, secs, millis)
    }
}
