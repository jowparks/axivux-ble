//
//  AxivuxDemoApp.swift
//  Example app for the standalone Swift driver in native/ios/ToyBroadcaster.swift.
//
//  The driver file is not copied into this example — the Xcode project references
//  it in place, so editing native/ios/ToyBroadcaster.swift and re-running picks up
//  the change.
//

import SwiftUI

@main
struct AxivuxDemoApp: App {
    @StateObject private var toy = ToyController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(toy)
        }
    }
}
