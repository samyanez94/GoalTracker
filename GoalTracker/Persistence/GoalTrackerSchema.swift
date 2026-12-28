//
//  GoalTrackerSchema.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/14/26.
//

import SwiftData

// MARK: - GoalTrackerSchemaV1

/// The first persisted SwiftData schema for GoalTracker.
///
/// Add future schema versions instead of editing this baseline after the app has user data that must be migrated.
enum GoalTrackerSchemaV1: VersionedSchema {
	static let versionIdentifier = Schema.Version(1, 0, 0)

	static var models: [any PersistentModel.Type] {
		[
			Goal.self,
			Tag.self
		]
	}
}

// MARK: - GoalTrackerMigrationPlan

/// Describes how GoalTracker's SwiftData schema evolves over time.
enum GoalTrackerMigrationPlan: SchemaMigrationPlan {
	static var schemas: [any VersionedSchema.Type] {
		[
			GoalTrackerSchemaV1.self, GoalTrackerSchemaV2.self
		]
	}

	static var stages: [MigrationStage] {
		[.lightweight(fromVersion: GoalTrackerSchemaV1.self, toVersion: GoalTrackerSchemaV2.self)]
	}
}

// MARK: - GoalTrackerModelContainer

/// Creates SwiftData containers using the app's versioned schema.
enum GoalTrackerModelContainer {
	nonisolated static let cloudKitIdentifier = "iCloud.com.samuel.Moku"

	nonisolated static func makeSchema() -> Schema {
		Schema(versionedSchema: GoalTrackerSchemaV2.self)
	}

	@MainActor
	static func make(isStoredInMemoryOnly: Bool = false) throws -> ModelContainer {
		let schema = makeSchema()
		let configuration = ModelConfiguration(
			schema: schema,
			isStoredInMemoryOnly: isStoredInMemoryOnly,
			cloudKitDatabase: isStoredInMemoryOnly
				? .none
				: .private(cloudKitIdentifier),
		)
		return try ModelContainer(
			for: schema,
			migrationPlan: GoalTrackerMigrationPlan.self,
			configurations: [configuration],
		)
	}
}
