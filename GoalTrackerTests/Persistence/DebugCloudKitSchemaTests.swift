#if DEBUG

import CoreData
import Foundation
import Testing

@testable import GoalTracker

@MainActor
struct DebugCloudKitSchemaTests {
	@Test
	func onlyExplicitDevelopmentLaunchesInitializeCloudKit() {
		let flag = DebugLaunchArguments.initializeCloudKitSchema
		#expect(DebugLaunchArguments.shouldInitializeCloudKitSchema(arguments: [flag], isRunningTests: false))
		#expect(!DebugLaunchArguments.shouldInitializeCloudKitSchema(arguments: [], isRunningTests: false))
		#expect(!DebugLaunchArguments.shouldInitializeCloudKitSchema(arguments: [flag], isRunningTests: true))
		#expect(
			!DebugLaunchArguments.shouldInitializeCloudKitSchema(
				arguments: [flag, DebugLaunchArguments.screenshotData],
				isRunningTests: false
			)
		)
	}

	@Test
	func schemaIncludesOptionalFieldsWithoutLoadingCloudKit() throws {
		let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
		let container = try DebugCloudKitSchema.makeContainer(in: directory)
		let entities = container.managedObjectModel.entitiesByName
		let goal = try #require(entities["Goal"])
		let record = try #require(entities["GoalProgressRecord"])
		#expect(goal.attributesByName["details"]?.attributeType == .stringAttributeType)
		#expect(goal.attributesByName["targetDate"]?.attributeType == .dateAttributeType)
		#expect(goal.attributesByName["historyID"]?.attributeType == .UUIDAttributeType)
		#expect(record.attributesByName["historyID"]?.attributeType == .UUIDAttributeType)
		#expect(record.relationshipsByName["goal"]?.destinationEntity == goal)
		let store = try #require(container.persistentStoreDescriptions.first)
		#expect(store.url == directory.appending(path: "Schema.sqlite"))
		#expect(store.cloudKitContainerOptions?.containerIdentifier == GoalTrackerModelContainer.cloudKitIdentifier)
		#expect(!store.shouldAddStoreAsynchronously)
	}
}

#endif
