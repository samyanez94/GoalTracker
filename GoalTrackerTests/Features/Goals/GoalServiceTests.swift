//
//  GoalServiceTests.swift
//  GoalTrackerTests
//
//  Created by Samuel Yanez on 5/14/26.
//  Copyright © 2026 Samuel Yanez. All rights reserved.
//

import Foundation
import SwiftData
import Testing

@testable import GoalTracker

// MARK: - GoalServiceTests

@MainActor
struct GoalServiceTests {
	@Test
	func `Incrementing measurable progress appends timestamped event`() async throws {
		let container = try makeContainer()
		let timestamp = Date(timeIntervalSinceReferenceDate: 123)
		let goal = makeGoal(
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		insert(goal, into: container)
		let service = makeService(in: container, now: { timestamp })

		let didChange = try service.incrementProgress(goal)

		#expect(didChange)
		#expect(goal.resolvedProgress.currentValue == 6)
		#expect(goal.resolvedProgress.events.map(\.delta) == [4, 2])
		#expect(goal.resolvedProgress.events.last?.timestamp == timestamp)
	}

	@Test
	func `Completing outcome goal appends timestamped event`() async throws {
		let container = try makeContainer()
		let timestamp = Date(timeIntervalSinceReferenceDate: 123)
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		insert(goal, into: container)
		let service = makeService(in: container, now: { timestamp })

		let didChange = try service.completeGoal(goal)

		#expect(didChange)
		#expect(goal.resolvedProgress.isCompleted)
		#expect(goal.resolvedProgress.events.map(\.delta) == [1])
		#expect(goal.resolvedProgress.events.last?.timestamp == timestamp)
	}

	@Test
	func `Recurring measurable progress updates current cadence period only`() async throws {
		let container = try makeContainer()
		let yesterday = date(year: 2026, month: 5, day: 27, hour: 12)
		let today = date(year: 2026, month: 5, day: 28, hour: 12)
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 10, timestamp: yesterday)
					],
					targetValue: 10,
					step: 5,
				)
			),
			recurrence: GoalRecurrence(cadence: .daily),
		)
		insert(goal, into: container)
		let service = makeService(in: container, now: { today })

		let didIncrement = try service.incrementProgress(goal)
		let didComplete = try service.completeGoal(goal)

		#expect(didIncrement == true)
		#expect(didComplete == true)
		#expect(goal.resolvedProgress.events.map(\.delta) == [10, 5, 5])
		#expect(goal.currentProgressValue(at: today) == 10)
		#expect(goal.isCompleted(at: today) == true)
	}

	@Test
	func `Custom progress update appends signed amount`() async throws {
		let container = try makeContainer()
		let timestamp = Date(timeIntervalSinceReferenceDate: 123)
		let goal = makeGoal(
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		insert(goal, into: container)
		let service = makeService(in: container, now: { timestamp })

		let didChange = try service.updateProgress(goal, by: 3.5)

		#expect(didChange)
		#expect(goal.resolvedProgress.currentValue == 7.5)
		#expect(goal.resolvedProgress.events.map(\.delta) == [4, 3.5])
		#expect(goal.resolvedProgress.events.last?.timestamp == timestamp)
	}

	@Test
	func `Deleting a progress event saves and updates measurable events`() async throws {
		let container = try makeContainer()
		let deletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 4, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(id: deletedEventID, delta: 2, timestamp: Date(timeIntervalSinceReferenceDate: 2)),
						GoalProgressEvent(delta: 3, timestamp: Date(timeIntervalSinceReferenceDate: 3))
					],
					targetValue: 10,
					step: 2,
				)
			),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		let didDelete = try service.deleteProgressEvent(id: deletedEventID, from: goal)

		#expect(didDelete)
		#expect(goal.resolvedProgress.events.map(\.delta) == [4, 3])
		#expect(goal.resolvedProgress.currentValue == 7)
	}

	@Test
	func `Blocked progress event delete leaves events unchanged`() async throws {
		let container = try makeContainer()
		let deletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(id: deletedEventID, delta: 10, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(delta: -3, timestamp: Date(timeIntervalSinceReferenceDate: 2))
					],
					targetValue: 10,
				)
			),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		let didDelete = try service.deleteProgressEvent(id: deletedEventID, from: goal)

		#expect(didDelete == false)
		#expect(goal.resolvedProgress.events.map(\.delta) == [10, -3])
		#expect(goal.resolvedProgress.currentValue == 7)
	}

	@Test
	func `Progress event delete save failure rolls back events and throws`() async throws {
		let container = try makeContainer()
		let deletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 4, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(id: deletedEventID, delta: 2, timestamp: Date(timeIntervalSinceReferenceDate: 2))
					],
					targetValue: 10,
				)
			),
		)
		insert(goal, into: container)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.deleteProgressEvent(id: deletedEventID, from: goal)
		}
		#expect(goal.resolvedProgress.events.map(\.delta) == [4, 2])
		#expect(goal.resolvedProgress.currentValue == 6)
	}

	@Test
	func `Deleting progress events saves and updates measurable events`() async throws {
		let container = try makeContainer()
		let firstDeletedEventID = UUID()
		let secondDeletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 4, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(id: firstDeletedEventID, delta: 2, timestamp: Date(timeIntervalSinceReferenceDate: 2)),
						GoalProgressEvent(id: secondDeletedEventID, delta: 3, timestamp: Date(timeIntervalSinceReferenceDate: 3))
					],
					targetValue: 10,
					step: 2,
				)
			),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		let didDelete = try service.deleteProgressEvents(
			ids: [firstDeletedEventID, secondDeletedEventID],
			from: goal,
		)

		#expect(didDelete)
		#expect(goal.resolvedProgress.events.map(\.delta) == [4])
		#expect(goal.resolvedProgress.currentValue == 4)
	}

	@Test
	func `Blocked progress event batch delete leaves events unchanged`() async throws {
		let container = try makeContainer()
		let firstDeletedEventID = UUID()
		let secondDeletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(id: firstDeletedEventID, delta: 10, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(id: secondDeletedEventID, delta: 2, timestamp: Date(timeIntervalSinceReferenceDate: 2)),
						GoalProgressEvent(delta: -3, timestamp: Date(timeIntervalSinceReferenceDate: 3))
					],
					targetValue: 10,
				)
			),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		let didDelete = try service.deleteProgressEvents(
			ids: [firstDeletedEventID, secondDeletedEventID],
			from: goal,
		)

		#expect(didDelete == false)
		#expect(goal.resolvedProgress.events.map(\.delta) == [10, 2, -3])
		#expect(goal.resolvedProgress.currentValue == 9)
	}

	@Test
	func `Progress event batch delete save failure rolls back events and throws`() async throws {
		let container = try makeContainer()
		let firstDeletedEventID = UUID()
		let secondDeletedEventID = UUID()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 4, timestamp: Date(timeIntervalSinceReferenceDate: 1)),
						GoalProgressEvent(id: firstDeletedEventID, delta: 2, timestamp: Date(timeIntervalSinceReferenceDate: 2)),
						GoalProgressEvent(id: secondDeletedEventID, delta: 3, timestamp: Date(timeIntervalSinceReferenceDate: 3))
					],
					targetValue: 10,
				)
			),
		)
		insert(goal, into: container)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.deleteProgressEvents(
				ids: [firstDeletedEventID, secondDeletedEventID],
				from: goal,
			)
		}
		#expect(goal.resolvedProgress.events.map(\.delta) == [4, 2, 3])
		#expect(goal.resolvedProgress.currentValue == 9)
	}

	@Test
	func `Recurring custom progress update applies to current cadence period only`() async throws {
		let container = try makeContainer()
		let yesterday = date(year: 2026, month: 5, day: 27, hour: 12)
		let today = date(year: 2026, month: 5, day: 28, hour: 12)
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 10, timestamp: yesterday),
						GoalProgressEvent(delta: 4, timestamp: today)
					],
					targetValue: 10,
					step: 5,
				)
			),
			recurrence: GoalRecurrence(cadence: .daily),
		)
		insert(goal, into: container)
		let service = makeService(in: container, now: { today })

		let didChange = try service.updateProgress(goal, by: 3)

		#expect(didChange)
		#expect(goal.resolvedProgress.events.map(\.delta) == [10, 4, 3])
		#expect(goal.currentProgressValue(at: yesterday) == 10)
		#expect(goal.currentProgressValue(at: today) == 7)
	}

	@Test
	func `Updating goal with a draft sets recurrence`() async throws {
		let container = try makeContainer()
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.updateGoal(
			goal,
			with: GoalDraft(
				name: goal.name,
				details: goal.details ?? "",
				progress: goal.resolvedProgress,
				recurrence: GoalRecurrence(cadence: .monthly),
			),
		)

		#expect(goal.recurrence == GoalRecurrence(cadence: .monthly))
	}

	@Test
	func `Updating goal with a draft saves reminder`() async throws {
		let container = try makeContainer()
		let targetDate = Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30)
		let reminder = GoalReminder()
		let goal = makeGoal(
			targetDate: targetDate,
			progress: .outcome(OutcomeProgress()),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.updateGoal(
			goal,
			with: GoalDraft(
				name: goal.name,
				details: goal.details ?? "",
				targetDate: targetDate,
				reminder: reminder,
				progress: goal.resolvedProgress,
			),
		)

		#expect(goal.reminder == reminder)
	}

	@Test
	func `Updating goal with a draft clears recurrence`() async throws {
		let container = try makeContainer()
		let goal = makeGoal(
			progress: .outcome(OutcomeProgress()),
			recurrence: GoalRecurrence(cadence: .daily),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.updateGoal(
			goal,
			with: GoalDraft(
				name: goal.name,
				details: goal.details ?? "",
				progress: goal.resolvedProgress,
				recurrence: nil,
			),
		)

		#expect(goal.recurrence == nil)
	}

	@Test
	func `Editing a draft initialized from a goal preserves unedited values`() async throws {
		let container = try makeContainer()
		let recurrence = GoalRecurrence(cadence: .weekly)
		let reminder = GoalReminder()
		let tag = Tag(name: "Health")
		let goal = makeGoal(
			reminder: reminder,
			progress: .outcome(OutcomeProgress()),
			recurrence: recurrence,
		)
		goal.tags = [tag]
		insert(goal, into: container)
		let service = makeService(in: container)

		var draft = GoalDraft(goal: goal)
		draft.name = "Updated Goal"
		try service.updateGoal(goal, with: draft)

		#expect(goal.name == "Updated Goal")
		#expect(goal.recurrence == recurrence)
		#expect(goal.reminder == reminder)
		#expect((goal.tags ?? []).map(\.id) == [tag.id])
	}

	@Test
	func `Editing measurable form progress preserves existing events`() async throws {
		let container = try makeContainer()
		let originalTimestamp = Date(timeIntervalSinceReferenceDate: 12)
		let goal = makeGoal(
			progress: .measurable(
				currentValue: 4,
				targetValue: 10,
				step: 2,
				timestamp: originalTimestamp,
			),
		)
		insert(goal, into: container)
		let service = makeService(
			in: container,
			now: { Date(timeIntervalSinceReferenceDate: 123) },
		)

		var draft = GoalDraft(goal: goal)
		draft.progress = .measurable(currentValue: .zero, targetValue: 12, step: 3)
		try service.updateGoal(goal, with: draft)

		let progress = try #require(goal.resolvedProgress.measurableProgress)
		#expect(progress.targetValue == 12)
		#expect(progress.step == 3)
		#expect(progress.currentValue == 4)
		#expect(progress.events.count == 1)
		#expect(progress.events.first?.delta == 4)
		#expect(progress.events.first?.timestamp == originalTimestamp)
	}

	@Test
	func `Editing measurable target and step preserves existing events`() async throws {
		let container = try makeContainer()
		let originalTimestamp = Date(timeIntervalSinceReferenceDate: 12)
		let goal = makeGoal(
			progress: .measurable(
				currentValue: 4,
				targetValue: 10,
				step: 2,
				timestamp: originalTimestamp,
			),
		)
		insert(goal, into: container)
		let service = makeService(
			in: container,
			now: { Date(timeIntervalSinceReferenceDate: 123) },
		)

		var draft = GoalDraft(goal: goal)
		draft.progress = .measurable(currentValue: 4, targetValue: 12, step: 3)
		try service.updateGoal(goal, with: draft)

		let progress = try #require(goal.resolvedProgress.measurableProgress)
		#expect(progress.targetValue == 12)
		#expect(progress.step == 3)
		#expect(progress.currentValue == 4)
		#expect(progress.events.count == 1)
		#expect(progress.events.first?.delta == 4)
		#expect(progress.events.first?.timestamp == originalTimestamp)
	}

	@Test
	func `Editing recurring goal reminder preserves current period progress`() async throws {
		let container = try makeContainer()
		let yesterday = date(year: 2026, month: 5, day: 27, hour: 12)
		let today = date(year: 2026, month: 5, day: 28, hour: 12)
		let reminder = GoalReminder()
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(delta: 10, timestamp: yesterday),
						GoalProgressEvent(delta: 5, timestamp: today)
					],
					targetValue: 10,
					step: 5,
				)
			),
			recurrence: GoalRecurrence(cadence: .daily),
		)
		insert(goal, into: container)
		let service = makeService(in: container, now: { today })

		var draft = GoalDraft(goal: goal)
		draft.reminder = reminder
		draft.progress = .measurable(
			currentValue: .zero,
			targetValue: try #require(goal.resolvedProgress.measurableProgress?.targetValue),
			step: try #require(goal.resolvedProgress.measurableProgress?.step),
		)
		try service.updateGoal(goal, with: draft)

		#expect(goal.reminder == reminder)
		#expect(goal.resolvedProgress.events.map(\.delta) == [10, 5])
		#expect(goal.currentProgressValue(at: today) == 5)
	}

	@Test
	func `Editing goal updates reminder`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let goal = makeGoal(
			targetDate: Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30),
			progress: .outcome(OutcomeProgress()),
		)
		let reminder = GoalReminder()
		insert(goal, into: container)
		let service = makeService(in: container, notificationScheduler: scheduler)

		var draft = GoalDraft(goal: goal)
		draft.reminder = reminder
		try service.updateGoal(goal, with: draft)

		#expect(goal.reminder == reminder)
		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds == [goal.id])
		#expect(scheduler.syncRequestsAuthorizationFlags == [true])
	}

	@Test
	func `Editing goal updates selected tags`() async throws {
		let container = try makeContainer()
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		let healthTag = Tag(name: "Health")
		let runningTag = Tag(name: "Running")
		insert(goal, into: container)
		let service = makeService(in: container)

		var draft = GoalDraft(goal: goal)
		draft.tags = [healthTag, runningTag].map { GoalTagDraft(tag: $0) }
		try service.updateGoal(goal, with: draft)

		#expect(Set((goal.tags ?? []).map(\.name)) == ["Health", "Running"])
	}

	@Test
	func `Editing goal deletes tags that are no longer used`() async throws {
		let container = try makeContainer()
		let oldTag = Tag(name: "Old")
		let newTag = Tag(name: "New")
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		goal.tags = [oldTag]
		insert(goal, into: container)
		container.mainContext.insert(newTag)
		try container.mainContext.save()
		let service = makeService(in: container)

		var draft = GoalDraft(goal: goal)
		draft.tags = [newTag].map { GoalTagDraft(tag: $0) }
		try service.updateGoal(goal, with: draft)

		#expect(Set(try fetchTags(in: container).map(\.name)) == ["New"])
	}

	@Test
	func `Deleting a goal removes it from the model context`() async throws {
		let container = try makeContainer()
		let goal = makeGoal(
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.deleteGoal(goal)

		#expect(try fetchGoals(in: container).isEmpty)
	}

	@Test
	func `Deleting a goal deletes tags that are no longer used`() async throws {
		let container = try makeContainer()
		let tag = Tag(name: "Solo")
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		goal.tags = [tag]
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.deleteGoal(goal)

		#expect(try fetchGoals(in: container).isEmpty)
		#expect(try fetchTags(in: container).isEmpty)
	}

	@Test
	func `Deleting a goal keeps tags used by another goal`() async throws {
		let container = try makeContainer()
		let tag = Tag(name: "Shared")
		let deletedGoal = makeGoal(name: "Deleted Goal", progress: .outcome(OutcomeProgress()))
		let retainedGoal = makeGoal(name: "Retained Goal", progress: .outcome(OutcomeProgress()))
		deletedGoal.tags = [tag]
		retainedGoal.tags = [tag]
		insert(deletedGoal, into: container)
		insert(retainedGoal, into: container)
		let service = makeService(in: container)

		try service.deleteGoal(deletedGoal)

		#expect(try fetchGoals(in: container).map(\.id) == [retainedGoal.id])
		#expect(try fetchTags(in: container).map(\.name) == ["Shared"])
	}

	@Test
	func `Deleting multiple goals removes them from the model context`() async throws {
		let container = try makeContainer()
		let firstGoal = makeGoal(
			name: "First Goal",
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		let secondGoal = makeGoal(
			name: "Second Goal",
			progress: .outcome(OutcomeProgress()),
		)
		let retainedGoal = makeGoal(
			name: "Retained Goal",
			progress: .outcome(OutcomeProgress.completed(timestamp: Date())),
		)
		insert(firstGoal, into: container)
		insert(secondGoal, into: container)
		insert(retainedGoal, into: container)
		let service = makeService(in: container)

		try service.deleteGoals([firstGoal, secondGoal])

		let remainingGoalIDs = try Set(fetchGoals(in: container).map(\.id))
		#expect(remainingGoalIDs == [retainedGoal.id])
	}

	@Test
	func `Bulk delete save failure rolls back deletions and throws`() async throws {
		let container = try makeContainer()
		let firstGoal = makeGoal(
			name: "First Goal",
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		let secondGoal = makeGoal(
			name: "Second Goal",
			progress: .outcome(OutcomeProgress()),
		)
		insert(firstGoal, into: container)
		insert(secondGoal, into: container)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.deleteGoals([firstGoal, secondGoal])
		}

		let remainingGoalIDs = try Set(fetchGoals(in: container).map(\.id))
		#expect(remainingGoalIDs == [firstGoal.id, secondGoal.id])
	}

	@Test
	func `Update save failure rolls back goal changes and tag cleanup`() async throws {
		let container = try makeContainer()
		let oldTag = Tag(name: "Old")
		let newTag = Tag(name: "New")
		let goal = makeGoal(
			name: "Original Goal",
			progress: .outcome(OutcomeProgress()),
		)
		goal.tags = [oldTag]
		insert(goal, into: container)
		container.mainContext.insert(newTag)
		try container.mainContext.save()
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			var draft = GoalDraft(goal: goal)
			draft.name = "Updated Goal"
			draft.reminder = GoalReminder()
			draft.tags = [newTag].map { GoalTagDraft(tag: $0) }
			try service.updateGoal(goal, with: draft)
		}

		#expect(goal.name == "Original Goal")
		#expect(goal.reminder == nil)
		#expect((goal.tags ?? []).map(\.name) == ["Old"])
		#expect(Set(try fetchTags(in: container).map(\.name)) == ["Old", "New"])
	}

	@Test
	func `Save failure rolls back progress changes and throws`() async throws {
		let container = try makeContainer()
		let goal = makeGoal(
			progress: .measurable(currentValue: 4, targetValue: 10, step: 2),
		)
		insert(goal, into: container)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.incrementProgress(goal)
		}
		#expect(goal.resolvedProgress.currentValue == 4)
	}

	@Test
	func `Adding a goal with a target date schedules notification reminder`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let goal = makeGoal(
			targetDate: Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30),
			reminder: GoalReminder(),
			progress: .outcome(OutcomeProgress()),
		)
		let service = makeService(in: container, notificationScheduler: scheduler)

		try service.addGoal(goal)

		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds == [goal.id])
		#expect(scheduler.syncRequestsAuthorizationFlags == [true])
		#expect(scheduler.canceledGoalIds.isEmpty)
	}

	@Test
	func `Adding a goal with a draft saves reminder`() async throws {
		let container = try makeContainer()
		let targetDate = Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30)
		let reminder = GoalReminder()
		let service = makeService(in: container)

		try service.addGoal(
			with: GoalDraft(
				name: "Read",
				details: "",
				targetDate: targetDate,
				reminder: reminder,
				progress: .outcome(OutcomeProgress()),
			),
		)

		let goal = try #require(
			fetchGoals(in: container)
				.first { goal in
					goal.name == "Read"
				}
		)
		#expect(goal.reminder == reminder)
		#expect(goal.targetDate == targetDate)
	}

	@Test
	func `Adding a goal with draft tags creates tags on save`() async throws {
		let container = try makeContainer()
		let service = makeService(in: container)

		try service.addGoal(
			with: GoalDraft(
				name: "Run",
				details: "",
				progress: .outcome(OutcomeProgress()),
				tags: [
					GoalTagDraft(name: "Health"),
					GoalTagDraft(name: "Running")
				],
			),
		)

		let goal = try #require(
			fetchGoals(in: container)
				.first { goal in
					goal.name == "Run"
				}
		)
		#expect(Set((goal.tags ?? []).map(\.name)) == ["Health", "Running"])
		#expect(Set(try fetchTags(in: container).map(\.name)) == ["Health", "Running"])
	}

	@Test
	func `Adding a goal with draft tags reuses matching persisted tag`() async throws {
		let container = try makeContainer()
		let existingTag = Tag(name: "Health")
		container.mainContext.insert(existingTag)
		try container.mainContext.save()
		let service = makeService(in: container)

		try service.addGoal(
			with: GoalDraft(
				name: "Run",
				details: "",
				progress: .outcome(OutcomeProgress()),
				tags: [
					GoalTagDraft(name: "health")
				],
			),
		)

		let tags = try fetchTags(in: container)
		let goal = try #require(
			fetchGoals(in: container)
				.first { goal in
					goal.name == "Run"
				}
		)
		#expect(tags.map(\.id) == [existingTag.id])
		#expect((goal.tags ?? []).map(\.id) == [existingTag.id])
	}

	@Test
	func `Adding a goal with draft tags rolls back draft tags on save failure`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: scheduler),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.addGoal(
				with: GoalDraft(
					name: "Run",
					details: "",
					progress: .outcome(OutcomeProgress()),
					tags: [
						GoalTagDraft(name: "Health")
					],
				),
			)
		}

		#expect(try fetchGoals(in: container).isEmpty)
		#expect(try fetchTags(in: container).isEmpty)
		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds.isEmpty)
	}

	@Test
	func `Updating a goal with draft tags creates new tags and deletes removed unused tags`() async throws {
		let container = try makeContainer()
		let oldTag = Tag(name: "Old")
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		goal.tags = [oldTag]
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.updateGoal(
			goal,
			with: GoalDraft(
				name: goal.name,
				details: goal.details ?? "",
				progress: goal.resolvedProgress,
				tags: [
					GoalTagDraft(name: "New")
				],
			),
		)

		#expect((goal.tags ?? []).map(\.name) == ["New"])
		#expect(try fetchTags(in: container).map(\.name) == ["New"])
	}

	@Test
	func `Updating a goal keeps retained selected tags when deleting removed unused tags`() async throws {
		let container = try makeContainer()
		let retainedTag = Tag(name: "Retained")
		let removedTag = Tag(name: "Removed")
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		goal.tags = [retainedTag, removedTag]
		insert(goal, into: container)
		let service = makeService(in: container)

		try service.updateGoal(
			goal,
			with: GoalDraft(
				name: goal.name,
				details: goal.details ?? "",
				progress: goal.resolvedProgress,
				tags: [
					GoalTagDraft(name: "Retained")
				],
			),
		)

		#expect((goal.tags ?? []).map(\.id) == [retainedTag.id])
		#expect(try fetchTags(in: container).map(\.id) == [retainedTag.id])
	}

	@Test
	func `Updating a goal with draft tags rolls back draft tags on save failure`() async throws {
		let container = try makeContainer()
		let oldTag = Tag(name: "Old")
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))
		goal.tags = [oldTag]
		insert(goal, into: container)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: ReminderSchedulingStub()),
			saveContext: {
				throw TestSaveError.failed
			},
		)

		#expect(throws: GoalService.SaveError.self) {
			try service.updateGoal(
				goal,
				with: GoalDraft(
					name: goal.name,
					details: goal.details ?? "",
					progress: goal.resolvedProgress,
					tags: [
						GoalTagDraft(name: "New")
					],
				),
			)
		}

		#expect((goal.tags ?? []).map(\.id) == [oldTag.id])
		#expect(try fetchTags(in: container).map(\.id) == [oldTag.id])
	}

	@Test
	func `Editing a goal without reminder eligibility delegates reminder sync`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let goal = makeGoal(
			targetDate: Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30),
			reminder: GoalReminder(),
			progress: .outcome(OutcomeProgress()),
		)
		insert(goal, into: container)
		let service = makeService(in: container, notificationScheduler: scheduler)

		var draft = GoalDraft(goal: goal)
		draft.targetDate = nil
		draft.reminder = nil
		try service.updateGoal(goal, with: draft)

		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds == [goal.id])
		#expect(scheduler.syncRequestsAuthorizationFlags == [true])
		#expect(scheduler.canceledGoalIds.isEmpty)
	}

	@Test
	func `Completing a goal delegates reminder sync`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let goal = makeGoal(
			targetDate: Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30),
			reminder: GoalReminder(),
			progress: .outcome(OutcomeProgress()),
		)
		insert(goal, into: container)
		let service = makeService(in: container, notificationScheduler: scheduler)

		_ = try service.completeGoal(goal)

		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds == [goal.id])
		#expect(scheduler.syncRequestsAuthorizationFlags == [false])
		#expect(scheduler.canceledGoalIds.isEmpty)
	}

	@Test
	func `Restoring a completed goal delegates reminder sync`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let goal = makeGoal(
			targetDate: Date(timeIntervalSinceReferenceDate: 60 * 60 * 24 * 30),
			reminder: GoalReminder(),
			progress: .outcome(OutcomeProgress.completed(timestamp: Date())),
		)
		insert(goal, into: container)
		let service = makeService(in: container, notificationScheduler: scheduler)

		_ = try service.toggleCompletion(goal)

		await waitForReminderSync()
		#expect(scheduler.syncedGoalIds == [goal.id])
		#expect(scheduler.syncRequestsAuthorizationFlags == [false])
	}

	@Test(arguments: [true, false])
	func `Disabling a reminder cancels and clears feedback only after a successful save`(
		saveSucceeds: Bool,
	) async throws {
		let container = try makeContainer()
		let goal = makeGoal(reminder: GoalReminder(), progress: .outcome(OutcomeProgress()))
		insert(goal, into: container)
		let originalReminder = goal.reminder
		let scheduler = FakeGoalReminderScheduler()
		scheduler.syncResult = .permissionDenied
		let coordinator = GoalReminderCoordinator(modelContext: container.mainContext, scheduler: scheduler)
		await coordinator.sync(
			state: GoalReminderSyncState(goal: goal),
			context: .goalSaved,
			requestsAuthorization: true,
		)
		let issueId = try #require(coordinator.issue(for: goal.id)?.id)
		let service = GoalService(
			modelContext: container.mainContext,
			reminderUpdates: coordinator,
			saveContext: {
				if !saveSucceeds { throw TestSaveError.failed }
				try container.mainContext.save()
			},
		)

		if saveSucceeds {
			try service.disableReminder(goal)
			#expect(goal.reminder == nil)
			#expect(coordinator.issue(for: goal.id) == nil)
			#expect(scheduler.canceledGoalIds == [goal.id])
			#expect(!container.mainContext.hasChanges)
		} else {
			#expect(throws: GoalService.SaveError.self) { try service.disableReminder(goal) }
			#expect(goal.reminder == originalReminder)
			#expect(coordinator.issue(for: goal.id)?.id == issueId)
			#expect(scheduler.canceledGoalIds.isEmpty)
		}
	}

	@Test
	func `Deleting goals cancels notification reminders`() async throws {
		let container = try makeContainer()
		let scheduler = FakeGoalReminderScheduler()
		let firstGoal = makeGoal(name: "First Goal", progress: .outcome(OutcomeProgress()))
		let secondGoal = makeGoal(name: "Second Goal", progress: .outcome(OutcomeProgress()))
		insert(firstGoal, into: container)
		insert(secondGoal, into: container)
		let service = makeService(in: container, notificationScheduler: scheduler)

		try service.deleteGoals([firstGoal, secondGoal])

		#expect(Set(scheduler.canceledGoalIds) == [firstGoal.id, secondGoal.id])
	}

	@Test
	func `Goal drafts ignore empty tags and reuse duplicate names`() async throws {
		let container = try makeContainer()
		let service = makeService(in: container)

		try service.addGoal(
			with: GoalDraft(
				name: "Run",
				details: "",
				progress: .outcome(OutcomeProgress()),
				tags: [
					GoalTagDraft(name: " # "),
					GoalTagDraft(name: "Health"),
					GoalTagDraft(name: "health")
				]
			)
		)

		let goal = try #require(fetchGoals(in: container).first)
		#expect((goal.tags ?? []).map(\.name) == ["Health"])
		#expect(try fetchTags(in: container).count == 1)
	}

	private func makeContainer() throws -> ModelContainer {
		try GoalTrackerModelContainer.make(isStoredInMemoryOnly: true)
	}

	private func makeService(
		in container: ModelContainer,
		notificationScheduler: FakeGoalReminderScheduler = FakeGoalReminderScheduler(),
		now: @escaping () -> Date = Date.init,
	) -> GoalService {
		GoalService(
			modelContext: container.mainContext,
			reminderUpdates: GoalReminderCoordinator(modelContext: container.mainContext, scheduler: notificationScheduler),
			now: now,
		)
	}

	private func insert(
		_ goal: Goal,
		into container: ModelContainer,
	) {
		container.mainContext.insert(goal)
		try? container.mainContext.save()
	}

	private func fetchGoals(in container: ModelContainer) throws -> [Goal] {
		try container.mainContext.fetch(FetchDescriptor<Goal>())
	}

	private func fetchTags(in container: ModelContainer) throws -> [GoalTrackerSchemaV2.Tag] {
		try container.mainContext.fetch(
			FetchDescriptor<GoalTrackerSchemaV2.Tag>(
				sortBy: [SortDescriptor<GoalTrackerSchemaV2.Tag>(\.normalizedName)],
			),
		)
	}

	private func waitForReminderSync() async {
		await Task.yield()
		await Task.yield()
	}

	private func makeGoal(
		name: String = "Test Goal",
		targetDate: Date? = nil,
		reminder: GoalReminder? = nil,
		progress: GoalProgress,
		recurrence: GoalRecurrence? = nil,
	) -> Goal {
		Goal(
			name: name,
			details: nil,
			targetDate: targetDate,
			reminder: reminder,
			createdAt: Date(timeIntervalSinceReferenceDate: 0),
			progress: progress,
			recurrence: recurrence,
		)
	}

	private func date(
		year: Int,
		month: Int,
		day: Int,
		hour: Int = 0,
	) -> Date {
		let calendar = Calendar.current
		let components = DateComponents(
			calendar: calendar,
			timeZone: calendar.timeZone,
			year: year,
			month: month,
			day: day,
			hour: hour,
		)
		guard let date = components.date else {
			preconditionFailure("Invalid test date.")
		}
		return date
	}

	private enum TestSaveError: Error {
		case failed
	}
}

// MARK: - FakeGoalReminderScheduler

@MainActor
private final class FakeGoalReminderScheduler: GoalReminderScheduling {
	var syncResult = GoalReminderSchedulingOutcome.scheduled

	var syncedGoalIds: [UUID] = []

	var syncRequestsAuthorizationFlags: [Bool] = []

	var canceledGoalIds: [UUID] = []

	func syncReminder(
		for state: GoalReminderSyncState,
		requestsAuthorization: Bool,
	) async throws -> GoalReminderSchedulingOutcome {
		syncedGoalIds.append(state.goalId)
		syncRequestsAuthorizationFlags.append(requestsAuthorization)
		return syncResult
	}

	func cancelReminders(for goalIds: [UUID]) {
		canceledGoalIds.append(contentsOf: goalIds)
	}
}
