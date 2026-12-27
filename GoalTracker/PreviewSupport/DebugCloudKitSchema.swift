#if DEBUG

import CoreData
import Foundation
import SwiftData

nonisolated enum DebugCloudKitSchema {
	/// Use a disposable store so schema generation never opens or migrates Moku's database.
	@concurrent
	static func initialize() async throws {
		let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: directory) }

		try autoreleasepool {
			let container = try makeContainer(in: directory)
			var loadError: Error?
			container.loadPersistentStores { _, error in
				loadError = error
			}
			if let loadError { throw loadError }

			let coordinator = container.persistentStoreCoordinator
			guard let store = coordinator.persistentStores.first else {
				throw CocoaError(.persistentStoreOpen)
			}
			defer { try? coordinator.remove(store) }
			try container.initializeCloudKitSchema()
		}
	}

	static func makeContainer(in directory: URL) throws -> NSPersistentCloudKitContainer {
		guard let model = NSManagedObjectModel.makeManagedObjectModel(for: GoalTrackerModelContainer.makeSchema()) else {
			throw CocoaError(.persistentStoreInvalidType)
		}
		let container = NSPersistentCloudKitContainer(name: "GoalTracker", managedObjectModel: model)
		let description = NSPersistentStoreDescription(url: directory.appending(path: "Schema.sqlite"))
		description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
			containerIdentifier: GoalTrackerModelContainer.cloudKitIdentifier
		)
		description.shouldAddStoreAsynchronously = false
		container.persistentStoreDescriptions = [description]
		return container
	}
}

#endif
