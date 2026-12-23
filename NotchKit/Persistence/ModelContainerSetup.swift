import Foundation
import SwiftData
import os

// MARK: - Versioned Schema

/// V1 schema — initial release models.
enum NotchKitSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [ClipboardItem.self, NoteModel.self, TodoItem.self]
    }
}

/// Migration plan for future schema changes.
/// Add new VersionedSchema versions and SchemaMigrationPlan stages here.
enum NotchKitMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [NotchKitSchemaV1.self]
    }
    static var stages: [MigrationStage] {
        // No migrations yet — add lightweight or custom stages here when V2 is introduced.
        []
    }
}

// MARK: - Container Setup

/// Creates and configures the SwiftData ModelContainer for the app.
enum ModelContainerSetup {

    static func create() -> ModelContainer {
        let schema = Schema(versionedSchema: NotchKitSchemaV1.self)
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let storeDirectory = appSupport.appendingPathComponent("NotchKit", isDirectory: true)
        try? FileManager.default.createDirectory(at: storeDirectory, withIntermediateDirectories: true)
        let storeURL = storeDirectory.appendingPathComponent("NotchKit.store")

        let config = ModelConfiguration(
            "NotchKit",
            schema: schema,
            url: storeURL
        )

        do {
            let container = try ModelContainer(
                for: schema,
                migrationPlan: NotchKitMigrationPlan.self,
                configurations: [config]
            )
            Logger.clipboard.info("SwiftData ModelContainer created (schema v1) at \(storeURL.path)")
            return container
        } catch {
            Logger.clipboard.error("Failed to create ModelContainer: \(error.localizedDescription)")
            // Fallback: in-memory only
            let fallbackConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [fallbackConfig])
            } catch {
                fatalError("NotchKit: Unable to create even an in-memory ModelContainer: \(error.localizedDescription)")
            }
        }
    }
}
