import Foundation
import SwiftData
import Testing

@testable import GoalTracker

@MainActor
struct GoalMigrationTests {
	@Test
	func upgradePreservesHistoryAndTags() throws {
		let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: directory) }
		let url = directory.appending(path: "Moku.store")
		let date = Date.now
		let histories: [GoalProgress] = [
			.outcome(.completed(timestamp: date)),
			.measurable(MeasurableProgress(currentValue: 3, targetValue: 10, step: 1))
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
		#expect(goals.map(\.progress) == histories)
		#expect(goals.first?.currentStreak(at: date) == 1)
		#expect(goals.allSatisfy { $0.tags?.first?.name == "Health" })
		#expect(try store.mainContext.fetchCount(FetchDescriptor<GoalProgressRecord>()) == 0)
	}
}
