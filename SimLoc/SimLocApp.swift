//
//  SimLocApp.swift
//  SimLoc
//
//  Created by hidemune on 3/17/26.
//

import SwiftUI

@main
struct SimLocApp: App {
    var body: some Scene {
        MenuBarExtra("SimLoc", systemImage: "iphone") {
            MenuBarView()
        }
        .menuBarExtraStyle(.menu)
    }
}
