//
//  ContentView.swift
//  SimLoc
//
//  Created by hidemune on 3/17/26.
//

import SwiftUI
import AppKit

struct MenuBarView: View {
    @State private var service = SimulatorService()

    var body: some View {
        Group {
            if service.groups.isEmpty {
                Text("Loading...")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(service.groups, id: \.runtime) { group in
                    Section(group.runtime) {
                        ForEach(group.simulators) { sim in
                            Button {
                                NSWorkspace.shared.open(sim.directoryURL)
                            } label: {
                                Text("\(sim.name) (\(sim.state))")
                            }
                        }
                    }
                }
                Divider()
                Button("Refresh") {
                    service.fetch()
                }
            }
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onAppear {
            service.fetch()
        }
    }
}
