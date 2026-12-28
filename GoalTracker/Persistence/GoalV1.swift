//
//  GoalV1.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/2/26.
//

import Foundation
import SwiftData

// MARK: - GoalTrackerSchemaV1.Goal

extension GoalTrackerSchemaV1 {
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
		/// The current progress summary for this goal.
		var progress: GoalProgress = GoalProgress.outcome(OutcomeProgress())
		/// Optional recurrence rules for goals that reset completion each cadence period.
		var recurrence: GoalRecurrence?
		/// Reusable tags associated with this goal.
		var tags: [Tag]? = []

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

	}
}
