import Foundation
import Observation
import SwiftUI

/// Plays a list of cues against a clock that can be paused and moved.
@MainActor @Observable
final class SubtitlePlayer {
    private(set) var fileName: String?
    private(set) var cues: [Cue] = []
    private(set) var time: TimeInterval = 0
    private(set) var isPlaying = false
    /// The cues on screen now. Only assigned when it changes, so the text isn't redrawn every tick.
    private(set) var activeCues: [Cue] = []
    var errorMessage: String?

    var isLoaded: Bool { !cues.isEmpty }
    var duration: TimeInterval { cues.map(\.end).max() ?? 0 }

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick: TimeInterval = 0
    /// Injected by the tests. Uptime doesn't jump when the wall clock is adjusted.
    @ObservationIgnored private let now: () -> TimeInterval

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.now = now
    }

    func open(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            load(try SRTParser.parse(Data(contentsOf: url)), name: url.lastPathComponent)
        } catch {
            errorMessage = "Couldn't open \(url.lastPathComponent). \(error.localizedDescription)"
        }
    }

    func load(_ cues: [Cue], name: String) {
        pause()
        self.cues = cues
        fileName = name
        errorMessage = nil
        seek(to: 0)
    }

    func togglePlayback() {
        isPlaying ? pause() : play()
    }

    func play() {
        guard isLoaded, !isPlaying else { return }
        if time >= duration { seek(to: 0) }
        lastTick = now()
        isPlaying = true
        let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // .common keeps the subtitles running while a slider or a menu is being tracked.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func pause() {
        if isPlaying { tick() }
        timer?.invalidate()
        timer = nil
        isPlaying = false
    }

    func seek(to newTime: TimeInterval) {
        lastTick = now()
        time = min(max(0, newTime), duration)
        updateActiveCues()
    }

    func skip(_ seconds: TimeInterval) {
        seek(to: time + seconds)
    }

    /// Goes to the start of the current subtitle, or to the one before when already near its start.
    func previousCue() {
        seek(to: cues.last { $0.start < time - 0.5 }?.start ?? 0)
    }

    func nextCue() {
        if let next = cues.first(where: { $0.start > time + 0.001 }) { seek(to: next.start) }
    }

    func tick() {
        guard isPlaying else { return }
        let current = now()
        time = min(time + current - lastTick, duration)
        lastTick = current
        updateActiveCues()
        if time >= duration {
            timer?.invalidate()
            timer = nil
            isPlaying = false
        }
    }

    private func updateActiveCues() {
        let active = cues.filter { $0.start <= time && time < $0.end }
        if active != activeCues { activeCues = active }
    }
}
