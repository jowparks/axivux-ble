//
//  ToyBroadcaster.swift
//  Standalone CoreBluetooth driver for AXIVUX / LoveSpouse-family BLE toys.
//
//  The toy is controlled by BLE *advertisements*, not by a GATT connection.
//  iOS cannot advertise manufacturer-specific data, so commands are encoded
//  as a list of 16-bit service UUIDs — the one advertising field Apple allows.
//
//  See docs/protocol.md for the packet format and how to capture your own
//  device's constants.
//

import CoreBluetooth
import Foundation

public final class ToyBroadcaster: NSObject {

    // MARK: - Device constants
    //
    // `head` and `tail` are specific to ONE physical unit. Capture your own with
    // tools/sniff_ads.py — see docs/reverse-engineering.md.

    /// 10 constant bytes, as five 16-bit service UUIDs (little-endian on air).
    public var head: [String] = ["08F9", "B349", "EEBE", "5ACC", "93C7"]

    /// Constant filler that pads the advertisement to the expected length.
    public var tail: [String] = ["0F0E", "1110", "1312", "1514", "1716", "1918"]

    /// (command, checksum) pairs captured from the vendor app.
    /// The checksum is a pure function of the command, so these always pair up.
    /// Index 0-9. Labels are unknown — see docs/reverse-engineering.md to label them.
    public var commands: [(cmd: String, checksum: String)] = [
        ("0AAC", "E540"),
        ("0AA8", "8220"),
        ("0AB2", "EAC1"),
        ("0AB7", "9479"),
        ("0AB9", "0E69"),
        ("0AAF", "CF28"),
        ("0A99", "2D5A"),
        ("0A8C", "C673"),
        ("0AAD", "FC98"),
        ("0ABD", "6909"),
    ]

    // MARK: - State

    private var manager: CBPeripheralManager!
    private var pendingStop: DispatchWorkItem?
    private var repeatTimer: Timer?

    /// Called when the Bluetooth stack becomes ready or unavailable.
    public var onStateChange: ((CBManagerState) -> Void)?

    public private(set) var isReady = false

    public override init() {
        super.init()
        manager = CBPeripheralManager(delegate: self, queue: nil)
    }

    // MARK: - Public API

    /// Broadcast a command by index into `commands`.
    /// - Parameters:
    ///   - index: 0-based index into `commands`.
    ///   - duration: how long to keep the advertisement up. ~250 ms is reliable.
    @discardableResult
    public func send(index: Int, duration: TimeInterval = 0.25) -> Bool {
        guard commands.indices.contains(index) else { return false }
        let entry = commands[index]
        return sendRaw(command: entry.cmd, checksum: entry.checksum, duration: duration)
    }

    /// Broadcast an arbitrary (command, checksum) pair.
    @discardableResult
    public func sendRaw(command: String, checksum: String, duration: TimeInterval = 0.25) -> Bool {
        guard isReady else { return false }

        let uuids = (head + [command, checksum] + tail).map { CBUUID(string: $0) }

        pendingStop?.cancel()
        manager.stopAdvertising()
        manager.startAdvertising([CBAdvertisementDataServiceUUIDsKey: uuids])

        guard duration > 0 else { return true }
        let work = DispatchWorkItem { [weak self] in self?.manager.stopAdvertising() }
        pendingStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
        return true
    }

    /// Hold a command by re-broadcasting it on an interval, the way the vendor app does.
    /// Call `stop()` to release.
    public func hold(index: Int, interval: TimeInterval = 0.2) {
        stop()
        guard commands.indices.contains(index) else { return }
        send(index: index, duration: 0)
        repeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.send(index: index, duration: 0)
        }
    }

    /// Stop any repeating broadcast and take the advertisement down.
    public func stop() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        pendingStop?.cancel()
        pendingStop = nil
        if isReady { manager.stopAdvertising() }
    }

    deinit {
        stop()
    }
}

// MARK: - CBPeripheralManagerDelegate

extension ToyBroadcaster: CBPeripheralManagerDelegate {
    public func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        isReady = (peripheral.state == .poweredOn)
        onStateChange?(peripheral.state)
    }
}
