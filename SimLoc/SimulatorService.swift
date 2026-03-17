//
//  SimulatorService.swift
//  SimLoc
//
//  Created by hidemune on 3/17/26.
//

import Foundation
import Observation

struct Simulator: Identifiable {
    let id: String
    let name: String
    let state: String

    var directoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/CoreSimulator/Devices/\(id)")
    }
}

@Observable
class SimulatorService {
    var groups: [(runtime: String, simulators: [Simulator])] = []

    func fetch() {
        Task {
            let result = await Self.loadSimulators()
            groups = result
        }
    }

    nonisolated static func loadSimulators() async -> [(runtime: String, simulators: [Simulator])] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["simctl", "list", "devices", "--json"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        guard (try? process.run()) != nil else { return [] }
        process.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = try? JSONDecoder().decode(SimctlOutput.self, from: data) else { return [] }

        var result: [(runtime: String, simulators: [Simulator])] = []
        for (key, devices) in output.devices {
            let runtime = formatRuntime(key)
            let sims = devices
                .filter { !($0.isDeleted ?? false) }
                .map { Simulator(id: $0.udid, name: $0.name, state: $0.state) }
            if !sims.isEmpty {
                result.append((runtime: runtime, simulators: sims))
            }
        }
        return result.sorted { $0.runtime > $1.runtime }
    }

    nonisolated private static func formatRuntime(_ key: String) -> String {
        let prefix = "com.apple.CoreSimulator.SimRuntime."
        var name = key.hasPrefix(prefix) ? String(key.dropFirst(prefix.count)) : key
        if let range = name.range(of: "-") {
            let os = String(name[name.startIndex..<range.lowerBound])
            let ver = String(name[range.upperBound...]).replacingOccurrences(of: "-", with: ".")
            name = "\(os) \(ver)"
        }
        return name
    }
}

private struct SimctlOutput: Decodable {
    let devices: [String: [SimctlDevice]]
}

private struct SimctlDevice: Decodable {
    let udid: String
    let name: String
    let state: String
    let isDeleted: Bool?
}
