//
//  ToyController.swift
//  A thin ObservableObject wrapper around ToyBroadcaster so SwiftUI can watch it.
//
//  ToyBroadcaster is deliberately UI-framework-agnostic: it reports Bluetooth state
//  through an `onStateChange` closure rather than @Published. This is the glue that
//  turns that into observable state.
//

import Combine
import CoreBluetooth
import Foundation

@MainActor
final class ToyController: ObservableObject {

    /// Bluetooth is powered on and advertising is possible.
    @Published private(set) var isReady = false

    /// Human-readable reason we are not ready, or "Ready" when we are.
    @Published private(set) var statusMessage = "Starting Bluetooth…"

    /// True while an advertisement is being repeated — held down or latched on.
    @Published private(set) var isBroadcasting = false

    /// Most recent broadcasts, newest first.
    @Published private(set) var log: [LogEntry] = []

    /// How often a repeating broadcast re-sends, in milliseconds. The vendor app does ~15/s.
    @Published var repeatIntervalMs: Double = 200

    private let broadcaster = ToyBroadcaster()

    struct LogEntry: Identifiable {
        let id = UUID()
        let time: Date
        let text: String
    }

    init() {
        broadcaster.onStateChange = { [weak self] state in
            Task { @MainActor in self?.apply(state) }
        }
    }

    /// The (command, checksum) pairs the driver is using, sorted weakest to strongest.
    var commands: [(cmd: String, checksum: String)] { broadcaster.commands }

    /// Send one advertisement for the given level.
    ///
    /// `commands` is sorted weakest to strongest, so the level *is* the command index. The toy
    /// latches whatever it last heard and keeps running it, so one send changes the setting —
    /// repeating only makes it more likely to be heard at all.
    func send(level: Int) {
        let ok = broadcaster.send(index: level, duration: 0.25)
        note(ok ? "send level \(level) (\(code(level)))"
                : "send level \(level) FAILED — \(statusMessage)")
    }

    /// Start re-broadcasting a level until `stopRepeating()`.
    func startRepeating(level: Int) {
        guard isReady else {
            note("repeat level \(level) FAILED — \(statusMessage)")
            return
        }
        broadcaster.hold(index: level, interval: repeatIntervalMs / 1000)
        isBroadcasting = true
        note("repeat level \(level) (\(code(level))) every \(Int(repeatIntervalMs))ms")
    }

    /// Stop re-broadcasting. Does **not** stop the toy — it keeps running the last command
    /// it heard. Send the off level for that.
    func stopRepeating() {
        guard isBroadcasting else { return }
        broadcaster.stop()
        isBroadcasting = false
        note("stop broadcasting")
    }

    func clearLog() { log.removeAll() }

    // MARK: - Internals

    private func code(_ level: Int) -> String {
        broadcaster.commands.indices.contains(level) ? broadcaster.commands[level].cmd : "?"
    }

    private func note(_ text: String) {
        log.insert(LogEntry(time: Date(), text: text), at: 0)
        if log.count > 60 { log.removeLast(log.count - 60) }
    }

    private func apply(_ state: CBManagerState) {
        isReady = broadcaster.isReady
        switch state {
        case .poweredOn:     statusMessage = "Ready"
        case .poweredOff:    statusMessage = "Bluetooth is off"
        case .unauthorized:  statusMessage = "Bluetooth permission denied — allow it in Settings"
        case .unsupported:   statusMessage = "This device cannot advertise (Simulator?)"
        case .resetting:     statusMessage = "Bluetooth is resetting…"
        case .unknown:       statusMessage = "Starting Bluetooth…"
        @unknown default:    statusMessage = "Unknown Bluetooth state"
        }
        if !isReady && isBroadcasting {
            broadcaster.stop()
            isBroadcasting = false
        }
    }
}
