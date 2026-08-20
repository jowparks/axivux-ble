//
//  ContentView.swift
//  An intensity slider and two ways to broadcast it.
//
//  The command table is sorted weakest to strongest, so a command index is an intensity
//  level. The mode *names* are still unknown — which command is "wave" and which is "off"
//  was never recorded. Working that out is a ten-minute job with this app and the toy in
//  your hand: see docs/reverse-engineering.md.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var toy: ToyController
    @State private var level: Double = 0
    @State private var isLatched = false

    private var levelIndex: Int { Int(level) }
    private var maxLevel: Int { max(toy.commands.count - 1, 1) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    status
                    intensity
                    buttons
                    interval
                    logSection
                }
                .padding()
            }
            .navigationTitle("AXIVUX Demo")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Pieces

    private var status: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)
            Text(toy.isBroadcasting ? "Broadcasting level \(levelIndex)" : toy.statusMessage)
                .font(.subheadline.weight(.medium))
            Spacer()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private var statusColor: Color {
        if toy.isBroadcasting { return .blue }
        return toy.isReady ? .green : .orange
    }

    /// Notches are the ten commands sorted weakest to strongest. Not a continuous scale —
    /// the firmware has no amplitude byte.
    private var intensity: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Intensity").font(.headline)
                Spacer()
                Text(levelCaption)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: $level, in: 0...Double(maxLevel), step: 1) {
                Text("Intensity")
            } minimumValueLabel: {
                Image(systemName: "minus")
            } maximumValueLabel: {
                Image(systemName: "plus")
            }
            .disabled(!toy.isReady)
            // step: 1 means this fires once per notch, not once per pixel of drag.
            .onChange(of: level) { newValue in
                let next = Int(newValue)
                // Moving the slider mid-broadcast retargets it; otherwise it is a one-shot,
                // which is enough because the toy latches whatever it last heard.
                if toy.isBroadcasting {
                    toy.startRepeating(level: next)
                } else {
                    toy.send(level: next)
                }
            }
            Text("Ten discrete modes ranked by hand, not a continuous ramp. Level 0 is the "
                 + "weakest command and is probably the off command — that has not been "
                 + "confirmed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private var levelCaption: String {
        guard toy.commands.indices.contains(levelIndex) else { return "level \(levelIndex)" }
        return "level \(levelIndex)  ·  \(toy.commands[levelIndex].cmd)"
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            PressAndHoldButton(
                title: isLatched ? "Latched on" : "Hold to send",
                isActive: toy.isBroadcasting && !isLatched,
                isEnabled: toy.isReady && !isLatched,
                onChange: { down in
                    if down {
                        toy.startRepeating(level: levelIndex)
                    } else {
                        toy.stopRepeating()
                    }
                }
            )

            Button {
                isLatched.toggle()
                if isLatched {
                    toy.startRepeating(level: levelIndex)
                } else {
                    toy.stopRepeating()
                }
            } label: {
                Label(isLatched ? "Stop" : "Keep sending",
                      systemImage: isLatched ? "stop.fill" : "infinity")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(isLatched ? .red : .accentColor)
            .disabled(!toy.isReady)

            Text("Holding re-sends while your finger is down. Keep sending latches it on. "
                 + "Neither stops the toy: dropping the advertisement leaves it running the "
                 + "last command it heard; slide to level 0 for that.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var interval: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Repeat interval").font(.subheadline)
                Spacer()
                Text("\(Int(toy.repeatIntervalMs)) ms")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: $toy.repeatIntervalMs, in: 50...1000, step: 50)
            Text("The vendor app re-advertises roughly 15×/second.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Log").font(.headline)
                Spacer()
                Button("Clear") { toy.clearLog() }
                    .font(.footnote)
                    .disabled(toy.log.isEmpty)
            }
            if toy.log.isEmpty {
                Text("Nothing broadcast yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(toy.log) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(entry.time, format: .dateTime.hour().minute().second())
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text(entry.text).font(.caption)
                        Spacer()
                    }
                }
            }
        }
    }
}

/// A momentary button: reports finger-down and finger-up rather than a tap.
///
/// A plain `Button` only fires on touch-up, which is no use for hold-to-send.
private struct PressAndHoldButton: View {
    let title: String
    let isActive: Bool
    let isEnabled: Bool
    let onChange: (Bool) -> Void

    @State private var isDown = false

    var body: some View {
        Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(background, in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(isDown || isActive ? Color.white : Color.accentColor)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard isEnabled, !isDown else { return }
                        isDown = true
                        onChange(true)
                    }
                    .onEnded { _ in
                        guard isDown else { return }
                        isDown = false
                        onChange(false)
                    }
            )
            .animation(.easeOut(duration: 0.12), value: isDown)
    }

    private var background: some ShapeStyle {
        (isDown || isActive) ? AnyShapeStyle(Color.accentColor)
                             : AnyShapeStyle(.quaternary.opacity(0.5))
    }
}

#Preview {
    ContentView().environmentObject(ToyController())
}
