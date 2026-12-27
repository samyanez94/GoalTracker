import CoreData
import Foundation
import SwiftData
import Testing

@testable import GoalTracker

@MainActor
struct GoalMigrationTests {
	@Test
	func v1MatchesThePreMigrationStore() throws {
		// Captured from a store written by 9a84af2. Generating both sides with
		// today's types would silently accept changes to the legacy payload.
		let schema = Schema(versionedSchema: GoalTrackerSchemaV1.self)
		let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: schema))
		let hashes = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
		#expect(
			hashes == [
				"Goal": "S7PJYtd0pQL0BSpxKVoCuWWfxUCnnVi4YtYui/t3E5o=",
				"Tag": "MKeEf7ML7+GhFqzWGgDDVp9TZBZsN6fR2uSekIswKOU="
			]
		)
	}

	@Test
	func upgradePreservesHistoryAndTags() throws {
		let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: directory) }
		let url = directory.appending(path: "Moku.store")
		let date = Date.now
		let completion = GoalProgressEvent(delta: 1, timestamp: date)
		let numeric = MeasurableProgress(currentValue: 3, targetValue: 10, step: 1)
		let histories: [GoalTrackerSchemaV1.GoalProgress] = [
			.outcome(.init(events: [completion])),
			.measurable(numeric)
		]
		try autoreleasepool {
			let schema = Schema(versionedSchema: GoalTrackerSchemaV1.self)
			let store = try ModelContainer(
				for: schema,
				configurations: [
					ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
				]
			)
			let tag = GoalTrackerSchemaV1.Tag(name: "Health")
			for (index, progress) in histories.enumerated() {
				let goal = GoalTrackerSchemaV1.Goal(
					name: String(index),
					progress: progress,
					recurrence: index == 0 ? GoalRecurrence(cadence: .daily) : nil
				)
				store.mainContext.insert(goal)
				goal.tags = [tag]
			}
			try store.mainContext.save()
		}
		let schema = Schema(versionedSchema: GoalTrackerSchemaV2.self)
		let store = try ModelContainer(
			for: schema,
			migrationPlan: GoalTrackerMigrationPlan.self,
			configurations: [
				ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
			]
		)
		let goals = try store.mainContext.fetch(FetchDescriptor<Goal>(sortBy: [SortDescriptor(\.name)]))
		let expected: [GoalProgress] = [
			.outcome(OutcomeProgress(events: [completion])),
			.measurable(numeric)
		]
		#expect(goals.map(\.progress) == expected)
		#expect(goals.first?.currentStreak(at: date) == 1)
		#expect(goals.allSatisfy { $0.tags?.first?.name == "Health" })
		#expect(try store.mainContext.fetchCount(FetchDescriptor<GoalProgressRecord>()) == 0)
	}
}
