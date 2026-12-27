import Foundation
import SwiftData
import Testing

@testable import GoalTracker

@MainActor
struct GoalProgressRecordTests {
	@Test
	func independentInsertsSurviveEditsAndMixedDeletion() throws {
		let store = try GoalTrackerModelContainer.make(isStoredInMemoryOnly: true)
		let context = store.mainContext
		let service = GoalService(modelContext: context, reminderUpdates: GoalReminderUpdatingSpy())
		let goal = Goal(name: "Read", progress: .measurable(currentValue: 3, targetValue: 12))
		context.insert(goal)
		try context.save()
		let legacy = try #require(goal.progress.events.first)
		try service.incrementProgress(goal)
		let first = try #require(goal.progressRecords?.first)
		let other = GoalProgressEvent(delta: 1, timestamp: first.timestamp.addingTimeInterval(-1))
		goal.addRecord(other)
		try context.save()
		#expect(goal.progress.events == [legacy])
		#expect(goal.resolvedProgress.events == [legacy, other, first.event])
		#expect(goal.currentProgressValue() == 5)

		var draft = GoalDraft(goal: goal)
		draft.name = "Books"
		try service.updateGoal(goal, with: draft)
		#expect(goal.progress.events == [legacy])
		try service.deleteProgressEvents(ids: [legacy.id, first.id], from: goal)

		let reader = ModelContext(store)
		let saved = try #require(reader.fetch(FetchDescriptor<Goal>()).first)
		#expect(saved.resolvedProgress.events == [other])
		#expect(saved.progress.events.isEmpty)
		#expect(try reader.fetchCount(FetchDescriptor<GoalProgressRecord>()) == 1)
		try service.deleteGoal(goal)
		#expect(try context.fetchCount(FetchDescriptor<GoalProgressRecord>()) == 0)
	}

	@Test
	func duplicateCompletionsNeedOnlyOneReset() {
		let goal = Goal(name: "Walk", progress: .outcome(), recurrence: GoalRecurrence(cadence: .daily))
		let date = ModelTestSupport.date(year: 2026, month: 5, day: 10, hour: 12)
		let event = GoalProgressEvent(delta: 1, timestamp: date)
		goal.addRecord(event)
		goal.addRecord(event)
		goal.addRecord(GoalProgressEvent(delta: 1, timestamp: date))
		#expect(goal.resolvedProgress.events.count == 2)
		#expect(goal.isCompleted(at: date))
		goal.toggleCompletion(timestamp: date.addingTimeInterval(1))
		#expect(!goal.isCompleted(at: date))
		#expect(goal.resolvedProgress.events.last?.delta == -1)
	}

	@Test
	func partialHistoryRecoversWhenAdditionArrives() {
		let goal = Goal(name: "Read", progress: .measurable(currentValue: 0, targetValue: 10))
		let now = Date.now
		goal.addRecord(GoalProgressEvent(delta: -2, timestamp: now))
		#expect(goal.currentProgressValue() == 0)
		goal.addRecord(GoalProgressEvent(delta: 5, timestamp: now.addingTimeInterval(-1)))
		#expect(goal.currentProgressValue() == 3)
	}

	@Test
	func trackingChangeIgnoresLateRecordsFromEarlierHistory() throws {
		let store = try GoalTrackerModelContainer.make(isStoredInMemoryOnly: true)
		let service = GoalService(modelContext: store.mainContext, reminderUpdates: GoalReminderUpdatingSpy())
		let goal = Goal(name: "Walk", progress: .outcome())
		try service.addGoal(goal)
		try service.completeGoal(goal)
		var draft = GoalDraft(goal: goal)
		draft.progress = .measurable(currentValue: 4, targetValue: 10)
		try service.updateGoal(goal, with: draft)
		let late = GoalProgressRecord(event: GoalProgressEvent(delta: 1, timestamp: .now))
		goal.progressRecords?.append(late)
		try store.mainContext.save()
		#expect(goal.currentProgressValue() == 4)
		#expect(goal.progress.events.isEmpty)
	}

	@Test
	func mixedDeletionCannotLeaveAnInvalidLegacyArray() throws {
		let store = try GoalTrackerModelContainer.make(isStoredInMemoryOnly: true)
		let context = store.mainContext
		let service = GoalService(modelContext: context, reminderUpdates: GoalReminderUpdatingSpy())
		let credit = GoalProgressEvent(delta: 4, timestamp: .now)
		let debit = GoalProgressEvent(delta: -3, timestamp: .now)
		let legacy = MeasurableProgress(events: [credit, debit], targetValue: 12)
		let goal = Goal(name: "Read", progress: .measurable(legacy))
		context.insert(goal)
		goal.updateProgress(by: 5)
		goal.incrementProgress()
		try context.save()
		let original = goal.resolvedProgress.events
		let increment = try #require(original.first { $0.delta == 1 })

		// The combined total would be 2, but the V1 field alone would total -3.
		let removed = try service.deleteProgressEvents(ids: [credit.id, increment.id], from: goal)
		#expect(!removed)
		#expect(goal.progress.events == [credit, debit])
		#expect(goal.resolvedProgress.events == original)
		#expect(!context.hasChanges)
	}

	@Test
	func failedDeletionRestoresBothSources() throws {
		let store = try GoalTrackerModelContainer.make(isStoredInMemoryOnly: true)
		let context = store.mainContext
		let goal = Goal(name: "Read", progress: .measurable(currentValue: 3, targetValue: 12))
		context.insert(goal)
		goal.incrementProgress()
		try context.save()
		let original = goal.resolvedProgress.events
		#expect(original.count == 2)
		let spy = GoalReminderUpdatingSpy()
		let service = GoalService(
			modelContext: context,
			reminderUpdates: spy,
			saveContext: { throw CocoaError(.fileWriteUnknown) }
		)
		#expect(throws: GoalService.SaveError.self) {
			try service.deleteProgressEvents(ids: Set(original.map(\.id)), from: goal)
		}
		#expect(goal.resolvedProgress.events == original)
		#expect(spy.changedGoalIDs.isEmpty)
	}
}
