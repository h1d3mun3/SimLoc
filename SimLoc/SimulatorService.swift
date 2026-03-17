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
        let devicesDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/CoreSimulator/Devices")

        guard let udids = try? FileManager.default.contentsOfDirectory(
            at: devicesDir, includingPropertiesForKeys: nil
        ) else { return [] }

        var byRuntime: [String: [Simulator]] = [:]

        for udidURL in udids {
            let plistURL = udidURL.appendingPathComponent("device.plist")
            guard
                let data = try? Data(contentsOf: plistURL),
                let plist = try? PropertyListDecoder().decode(DevicePlist.self, from: data),
                !plist.isDeleted
            else { continue }

            let runtime = formatRuntime(plist.runtime)
            let sim = Simulator(id: plist.UDID, name: plist.name, state: formatState(plist.state))
            byRuntime[runtime, default: []].append(sim)
        }

        return byRuntime
            .map { (runtime: $0.key, simulators: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.runtime > $1.runtime }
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

    nonisolated private static func formatState(_ state: Int) -> String {
        switch state {
        case 1: return "Shutdown"
        case 3: return "Booted"
        default: return "Unknown"
        }
    }
}

private struct DevicePlist: Decodable {
    let UDID: String
    let name: String
    let runtime: String
    let state: Int
    let isDeleted: Bool

    enum CodingKeys: String, CodingKey {
        case UDID, name, runtime, state, isDeleted
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        UDID = try c.decode(String.self, forKey: .UDID)
        name = try c.decode(String.self, forKey: .name)
        runtime = try c.decode(String.self, forKey: .runtime)
        state = try c.decode(Int.self, forKey: .state)
        isDeleted = (try? c.decode(Bool.self, forKey: .isDeleted)) ?? false
    }
}
