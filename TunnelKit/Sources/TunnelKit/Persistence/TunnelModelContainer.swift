import Foundation
import SwiftData

@MainActor
public enum TunnelModelContainer {
    public static let appGroupIdentifier = "group.com.driksha.tunnel"

    public static let shared: ModelContainer = {
        let schema = Schema([
            TunnelSessionRecord.self,
            TunnelStudyNote.self
        ])

        let configuration: ModelConfiguration
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let storeURL = groupURL.appendingPathComponent("tunnel.store")
            configuration = ModelConfiguration(schema: schema, url: storeURL)
        } else {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        }

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            if let fallback = try? ModelContainer(for: schema, configurations: [memoryConfig]) {
                return fallback
            }
            fatalError("Failed to initialize Tunnel ModelContainer: \(error)")
        }
    }()

    public static func makeInMemoryForTesting() throws -> ModelContainer {
        let schema = Schema([
            TunnelSessionRecord.self,
            TunnelStudyNote.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
