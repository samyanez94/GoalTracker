//
//  GoalDraft.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/13/26.
//

import Foundation

/// Editable goal values submitted to `GoalService`, independent of form presentation state.
struct GoalDraft {
	var name: String
	var details: String
	var targetDate: Date?
	var reminder: GoalReminder?
	var progress: GoalProgress
	var recurrence: GoalRecurrence?
	var tags: [GoalTagDraft]

	static let empty = GoalDraft(
		name: "",
		details: "",
		targetDate: nil,
		reminder: nil,
		progress: .outcome(OutcomeProgress()),
		recurrence: nil,
	)

	init(
		name: String,
		details: String,
		targetDate: Date? = nil,
		reminder: GoalReminder? = nil,
		progress: GoalProgress,
		recurrence: GoalRecurrence? = nil,
		tags: [GoalTagDraft] = [],
	) {
		self.name = name
		self.details = details
		self.targetDate = targetDate
		self.reminder = reminder
		self.progress = progress
		self.recurrence = recurrence
		self.tags = tags
	}

	init(
		name: String,
		details: String,
		targetDate: Date? = nil,
		reminder: GoalReminder? = nil,
		progress: GoalProgress,
		recurrence: GoalRecurrence? = nil,
		tags: [Tag],
	) {
		self.init(
			name: name,
			details: details,
			targetDate: targetDate,
			reminder: reminder,
			progress: progress,
			recurrence: recurrence,
			tags: tags.map { tag in
				GoalTagDraft(tag: tag)
			},
		)
	}

	init(goal: Goal) {
		name = goal.name
		details = goal.details ?? ""
		targetDate = goal.targetDate
		reminder = goal.reminder
		progress = goal.resolvedProgress
		recurrence = goal.recurrence
		tags = (goal.tags ?? [])
			.map { tag in
				GoalTagDraft(tag: tag)
			}
	}

	var normalizedDetails: String? {
		let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
		return trimmedDetails.isEmpty ? nil : trimmedDetails
	}
}
