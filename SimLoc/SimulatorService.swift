//
//  SimulatorService.swift
//  SimLoc
//
//  Created by hidemune on 3/17/26.
//

import Foundation
import Observation

struct AppContainer: Identifiable {
    let id: String
    let name: String
    let dataURL: URL
}

struct Simulator: Identifiable {
    let id: String
    let name: String
    let state: String
    let apps: [AppContainer]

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

    func deleteSimulators(_ simulators: [Simulator]) async {
        let shutdownIDs = simulators
            .filter { $0.state == "Shutdown" }
            .map { $0.id }
        guard !shutdownIDs.isEmpty else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["simctl", "delete"] + shutdownIDs
        try? process.run()
        process.waitUntilExit()

        let result = await Self.loadSimulators()
        await MainActor.run { groups = result }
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
            let apps = loadApps(deviceDir: udidURL)
            let sim = Simulator(id: plist.UDID, name: plist.name, state: formatState(plist.state), apps: apps)
            byRuntime[runtime, default: []].append(sim)
        }

        return byRuntime
            .map { (runtime: $0.key, simulators: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.runtime > $1.runtime }
    }

    nonisolated private static func loadApps(deviceDir: URL) -> [AppContainer] {
        let fm = FileManager.default
        let containersDir = deviceDir.appendingPathComponent("data/Containers")
        let bundleBase = containersDir.appendingPathComponent("Bundle/Application")
        let dataBase = containersDir.appendingPathComponent("Data/Application")

        // Build map of bundleID -> dataURL
        var bundleIDToDataURL: [String: URL] = [:]
        if let dataUUIDs = try? fm.contentsOfDirectory(at: dataBase, includingPropertiesForKeys: nil) {
            for dataUUID in dataUUIDs {
                let metaURL = dataUUID.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
                if let data = try? Data(contentsOf: metaURL),
                   let plist = try? PropertyListDecoder().decode(ContainerMetadata.self, from: data) {
                    bundleIDToDataURL[plist.MCMMetadataIdentifier] = dataUUID
                }
            }
        }

        guard let bundleUUIDs = try? fm.contentsOfDirectory(at: bundleBase, includingPropertiesForKeys: nil) else {
            return []
        }

        var apps: [AppContainer] = []
        for bundleUUID in bundleUUIDs {
            guard let contents = try? fm.contentsOfDirectory(at: bundleUUID, includingPropertiesForKeys: nil),
                  let appDir = contents.first(where: { $0.pathExtension == "app" }) else { continue }

            let appName = appDir.deletingPathExtension().lastPathComponent

            let metaURL = bundleUUID.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
            guard let data = try? Data(contentsOf: metaURL),
                  let plist = try? PropertyListDecoder().decode(ContainerMetadata.self, from: data),
                  let dataURL = bundleIDToDataURL[plist.MCMMetadataIdentifier] else { continue }

            apps.append(AppContainer(id: bundleUUID.lastPathComponent, name: appName, dataURL: dataURL))
        }

        return apps.sorted { $0.name < $1.name }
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

private struct ContainerMetadata: Decodable {
    let MCMMetadataIdentifier: String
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
