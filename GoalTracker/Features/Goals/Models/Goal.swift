//
//  Goal.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/2/26.
//

import Foundation
import SwiftData

// MARK: - GoalTrackerSchemaV2.Goal

extension GoalTrackerSchemaV2 {
	/// A model representing a goal the user is working toward.
	///
	/// A goal combines user-editable details, scheduling metadata, tags, and progress state. For recurring goals, completion and progress are evaluated within the relevant recurrence period; otherwise, they are evaluated against the goal's overall progress history.
	@Model
	final class Goal {
		/// A stable app-level identifier for navigation and lookups.
		var id: UUID = UUID()
		/// The short title shown in lists and detail screens.
		var name: String = ""
		/// Optional longer notes about the goal.
		var details: String?
		/// The date the goal was created.
		var createdAt: Date = Date()
		/// An optional target date for completing the goal.
		var targetDate: Date?
		/// An optional notification reminder for the target date or recurring cadence.
		var reminder: GoalReminder? = nil
		/// Configuration and V1 history only. Use resolvedProgress for calculations.
		var progress: GoalProgress = GoalProgress.outcome(OutcomeProgress())
		/// Optional recurrence rules for goals that reset completion each cadence period.
		var recurrence: GoalRecurrence?
		/// Reusable tags associated with this goal.
		var tags: [Tag]? = []
		/// Changes only when switching tracking type, isolating late writes to the old history.
		var historyID: UUID?
		@Relationship(deleteRule: .cascade, inverse: \GoalProgressRecord.goal)
		var progressRecords: [GoalProgressRecord]? = []

		/// Whether the goal is recurring.
		var isRecurring: Bool { recurrence != nil }

		func status(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> GoalStatus {
			if isCompleted(at: date, calendar: calendar) {
				return .completed
			}
			if currentProgressValue(at: date, calendar: calendar) > 0 {
				return .inProgress
			}
			return .pending
		}

		func isCompleted(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			resolvedProgress.isCompleted(in: activeProgressPeriod(containing: date, calendar: calendar))
		}

		func currentProgressValue(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Double {
			resolvedProgress.currentValue(in: activeProgressPeriod(containing: date, calendar: calendar))
		}

		func isPastTargetDate(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			guard let targetDate,
				!isCompleted(at: date, calendar: calendar)
			else {
				return false
			}
			return calendar.startOfDay(for: targetDate) < calendar.startOfDay(for: date)
		}

		func currentStreak(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Int? {
			guard let recurrence else {
				return nil
			}
			let resolvedProgress = self.resolvedProgress
			var streak = 0
			var period = recurrence.period(containing: date, calendar: calendar)
			if let currentPeriod = period,
				!resolvedProgress.isCompleted(in: currentPeriod)
			{
				period = recurrence.period(before: currentPeriod, calendar: calendar)
			}
			while let currentPeriod = period,
				resolvedProgress.isCompleted(in: currentPeriod)
			{
				streak += 1
				period = recurrence.period(before: currentPeriod, calendar: calendar)
			}
			return streak
		}

		func canDecrementProgress(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			resolvedProgress.canDecrement(in: activeProgressPeriod(containing: date, calendar: calendar))
		}

		func canIncrementProgress(
			at date: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			resolvedProgress.canIncrement(in: activeProgressPeriod(containing: date, calendar: calendar))
		}

		@discardableResult
		func complete(
			timestamp: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			recordChange { progress in
				progress.complete(
					in: activeProgressPeriod(containing: timestamp, calendar: calendar),
					timestamp: timestamp,
				)
			}
		}

		@discardableResult
		func toggleCompletion(
			timestamp: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			recordChange { progress in
				progress.toggleCompletion(
					in: activeProgressPeriod(containing: timestamp, calendar: calendar),
					timestamp: timestamp,
				)
			}
		}

		@discardableResult
		func incrementProgress(
			timestamp: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			recordChange { progress in
				progress.increment(
					in: activeProgressPeriod(containing: timestamp, calendar: calendar),
					timestamp: timestamp,
				)
			}
		}

		@discardableResult
		func decrementProgress(
			timestamp: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			recordChange { progress in
				progress.decrement(
					in: activeProgressPeriod(containing: timestamp, calendar: calendar),
					timestamp: timestamp,
				)
			}
		}

		@discardableResult
		func updateProgress(
			by amount: Double,
			timestamp: Date = Date(),
			calendar: Calendar = .current,
		) -> Bool {
			recordChange { progress in
				progress.update(
					by: amount,
					in: activeProgressPeriod(containing: timestamp, calendar: calendar),
					timestamp: timestamp,
				)
			}
		}

		init(
			id: UUID = UUID(),
			name: String,
			details: String? = nil,
			targetDate: Date? = nil,
			reminder: GoalReminder? = nil,
			createdAt: Date = Date(),
			progress: GoalProgress,
			recurrence: GoalRecurrence? = nil,
		) {
			self.id = id
			self.name = name
			self.details = details
			self.targetDate = targetDate
			self.reminder = reminder
			self.createdAt = createdAt
			self.progress = progress
			self.recurrence = recurrence
		}

		private func recordChange(_ change: (inout GoalProgress) -> Bool) -> Bool {
			var value = resolvedProgress
			guard change(&value), let event = value.events.last else { return false }
			addRecord(event)
			return true
		}

		/// New goals start with configuration only in the V1 field.
		func storeInitialEventsAsRecords() {
			let events = progress.events
			guard !events.isEmpty else { return }
			switch progress {
			case .outcome:
				progress = .outcome()
			case .measurable(let value):
				progress = .measurable(value.replacingEvents(with: []))
			}
			for event in events {
				addRecord(event)
			}
		}

		func addRecord(_ event: GoalProgressEvent, hidesLegacyEvent: Bool = false) {
			let record = GoalProgressRecord(event: event)
			record.historyID = historyID
			record.hidesLegacyEvent = hidesLegacyEvent
			if progressRecords == nil { progressRecords = [] }
			progressRecords?.append(record)
		}

		private func activeProgressPeriod(
			containing date: Date,
			calendar: Calendar,
		) -> DateInterval? {
			recurrence?.period(containing: date, calendar: calendar)
		}
	}
}

// MARK: - Goal

typealias Goal = GoalTrackerSchemaV2.Goal
