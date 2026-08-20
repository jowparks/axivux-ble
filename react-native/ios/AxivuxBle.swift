//
//  AxivuxBle.swift
//  React Native bridge for the AXIVUX / LoveSpouse advertisement protocol.
//

import CoreBluetooth
import Foundation
import React

@objc(AxivuxBle)
class AxivuxBle: NSObject {

    private var manager: CBPeripheralManager!
    private var pendingStop: DispatchWorkItem?
    private var repeatTimer: Timer?
    private var ready = false

    private var head: [String] = ["08F9", "B349", "EEBE", "5ACC", "93C7"]
    private var tail: [String] = ["0F0E", "1110", "1312", "1514", "1716", "1918"]
    // Ordered weakest to strongest — index 0 is the lowest setting, 9 the highest. Ranked by
    // hand against one physical unit; see docs/protocol.md. Not the capture order.
    private var commands: [[String]] = [
        ["0ABD", "6909"], ["0AB9", "0E69"], ["0AB7", "9479"], ["0AB2", "EAC1"], ["0AA8", "8220"],
        ["0AAC", "E540"], ["0AAF", "CF28"], ["0AAD", "FC98"], ["0A99", "2D5A"], ["0A8C", "C673"],
    ]

    override init() {
        super.init()
        manager = CBPeripheralManager(delegate: self, queue: nil)
    }

    @objc static func requiresMainQueueSetup() -> Bool { true }

    // MARK: - Exported methods

    @objc(isSupported:rejecter:)
    func isSupported(_ resolve: RCTPromiseResolveBlock, rejecter reject: RCTPromiseRejectBlock) {
        resolve(ready)
    }

    @objc(send:durationMs:resolver:rejecter:)
    func send(_ index: NSNumber,
              durationMs: NSNumber,
              resolver resolve: RCTPromiseResolveBlock,
              rejecter reject: RCTPromiseRejectBlock) {
        let i = index.intValue
        guard commands.indices.contains(i) else {
            reject("bad_index", "No command at index \(i)", nil); return
        }
        let pair = commands[i]
        resolve(broadcast(command: pair[0], checksum: pair[1], durationMs: durationMs.doubleValue))
    }

    @objc(sendRaw:checksum:durationMs:resolver:rejecter:)
    func sendRaw(_ command: NSString,
                 checksum: NSString,
                 durationMs: NSNumber,
                 resolver resolve: RCTPromiseResolveBlock,
                 rejecter reject: RCTPromiseRejectBlock) {
        resolve(broadcast(command: command as String,
                          checksum: checksum as String,
                          durationMs: durationMs.doubleValue))
    }

    @objc(hold:intervalMs:resolver:rejecter:)
    func hold(_ index: NSNumber,
              intervalMs: NSNumber,
              resolver resolve: RCTPromiseResolveBlock,
              rejecter reject: RCTPromiseRejectBlock) {
        let i = index.intValue
        guard commands.indices.contains(i) else {
            reject("bad_index", "No command at index \(i)", nil); return
        }
        let pair = commands[i]
        let interval = intervalMs.doubleValue / 1000.0

        DispatchQueue.main.async {
            self.clearTimers()
            _ = self.broadcast(command: pair[0], checksum: pair[1], durationMs: 0)
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                _ = self?.broadcast(command: pair[0], checksum: pair[1], durationMs: 0)
            }
        }
        resolve(true)
    }

    @objc(stop:rejecter:)
    func stop(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: RCTPromiseRejectBlock) {
        DispatchQueue.main.async {
            self.clearTimers()
            if self.ready { self.manager.stopAdvertising() }
            resolve(true)
        }
    }

    @objc(setConstants:tail:commands:resolver:rejecter:)
    func setConstants(_ newHead: NSArray,
                      tail newTail: NSArray,
                      commands newCommands: NSArray,
                      resolver resolve: RCTPromiseResolveBlock,
                      rejecter reject: RCTPromiseRejectBlock) {
        guard let h = newHead as? [String],
              let t = newTail as? [String],
              let c = newCommands as? [[String]] else {
            reject("bad_args", "Expected [String], [String], [[String]]", nil); return
        }
        head = h; tail = t; commands = c
        resolve(true)
    }

    @objc(getConstants:rejecter:)
    func getConstants(_ resolve: RCTPromiseResolveBlock, rejecter reject: RCTPromiseRejectBlock) {
        resolve(["head": head, "tail": tail, "commands": commands])
    }

    // MARK: - Internals

    private func clearTimers() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        pendingStop?.cancel()
        pendingStop = nil
    }

    private func broadcast(command: String, checksum: String, durationMs: Double) -> Bool {
        guard ready else { return false }
        let uuids = (head + [command, checksum] + tail).map { CBUUID(string: $0) }

        pendingStop?.cancel()
        manager.stopAdvertising()
        manager.startAdvertising([CBAdvertisementDataServiceUUIDsKey: uuids])

        guard durationMs > 0 else { return true }
        let work = DispatchWorkItem { [weak self] in self?.manager.stopAdvertising() }
        pendingStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + durationMs / 1000.0, execute: work)
        return true
    }
}

extension AxivuxBle: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        ready = (peripheral.state == .poweredOn)
    }
}
