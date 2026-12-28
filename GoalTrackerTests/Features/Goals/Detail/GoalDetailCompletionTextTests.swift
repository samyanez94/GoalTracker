//
//  GoalDetailCompletionTextTests.swift
//  GoalTrackerTests
//
//  Created by Codex on 6/11/26.
//  Copyright © 2026 Samuel Yanez. All rights reserved.
//

import Foundation
import Testing

@testable import GoalTracker

@MainActor
struct GoalDetailCompletionTextTests {
	@Test
	func `One-time outcome detail completion footer includes completion date`() throws {
		let goal = makeGoal(
			progress: .outcome(
				OutcomeProgress.completed(
					timestamp: ModelTestSupport.date(year: 2026, month: 6, day: 11),
				)
			),
		)

		let text = try #require(
			goal.detailCompletionFooterText(
				at: ModelTestSupport.date(year: 2026, month: 6, day: 12),
				calendar: ModelTestSupport.calendar,
				locale: Locale(identifier: "en_US"),
			)
		)

		#expect(String(localized: text) == "Completed on Jun 11, 2026")
	}

	@Test
	func `Completing again after duplicate completions and a reset shows the new date`() throws {
		let goal = makeGoal(progress: .outcome())
		let first = ModelTestSupport.date(year: 2026, month: 6, day: 8)
		let reset = ModelTestSupport.date(year: 2026, month: 6, day: 9)
		let latest = ModelTestSupport.date(year: 2026, month: 6, day: 10)
		goal.addRecord(GoalProgressEvent(delta: 1, timestamp: first))
		goal.addRecord(GoalProgressEvent(delta: 1, timestamp: first))
		goal.toggleCompletion(timestamp: reset)
		#expect(goal.detailCompletionFooterText(at: reset) == nil)

		goal.complete(timestamp: latest)
		let text = try #require(
			goal.detailCompletionFooterText(
				at: latest,
				calendar: ModelTestSupport.calendar,
				locale: Locale(identifier: "en_US"),
			)
		)
		#expect(String(localized: text) == "Completed on Jun 10, 2026")
	}

	@Test
	func `An older reset arriving late does not hide the latest binary completion date`() throws {
		let goal = makeGoal(progress: .outcome())
		let latest = ModelTestSupport.date(year: 2026, month: 6, day: 11)
		goal.addRecord(GoalProgressEvent(delta: 1, timestamp: latest))
		goal.addRecord(GoalProgressEvent(delta: -1, timestamp: latest.addingTimeInterval(-60)))

		let text = try #require(
			goal.detailCompletionFooterText(
				at: latest,
				calendar: ModelTestSupport.calendar,
				locale: Locale(identifier: "en_US"),
			)
		)
		#expect(String(localized: text) == "Completed on Jun 11, 2026")
	}

	@Test
	func `One-time measurable detail completion footer uses event that reaches target`() throws {
		let goal = makeGoal(
			progress: .measurable(
				MeasurableProgress(
					events: [
						GoalProgressEvent(
							delta: 4,
							timestamp: ModelTestSupport.date(year: 2026, month: 6, day: 9),
						),
						GoalProgressEvent(
							delta: 6,
							timestamp: ModelTestSupport.date(year: 2026, month: 6, day: 11),
						)
					],
					targetValue: 10,
				)
			),
		)

		let text = try #require(
			goal.detailCompletionFooterText(
				at: ModelTestSupport.date(year: 2026, month: 6, day: 12),
				calendar: ModelTestSupport.calendar,
				locale: Locale(identifier: "en_US"),
			)
		)

		#expect(String(localized: text) == "Completed on Jun 11, 2026")
	}

	@Test
	func `Daily recurring detail completion footer says reset tomorrow`() throws {
		let goal = makeGoal(
			progress: .outcome(
				OutcomeProgress.completed(
					timestamp: ModelTestSupport.date(year: 2026, month: 6, day: 11),
				)
			),
			recurrence: GoalRecurrence(cadence: .daily),
		)

		let text = try #require(
			goal.detailCompletionFooterText(
				at: ModelTestSupport.date(year: 2026, month: 6, day: 11, hour: 12),
				calendar: ModelTestSupport.calendar,
			)
		)

		#expect(String(localized: text) == "Completed today. Resets tomorrow")
	}

	@Test
	func `Weekly recurring detail completion footer says days until reset`() throws {
		let goal = makeGoal(
			progress: .outcome(
				OutcomeProgress.completed(
					timestamp: ModelTestSupport.date(year: 2026, month: 6, day: 12),
				)
			),
			recurrence: GoalRecurrence(cadence: .weekly),
		)

		let text = try #require(
			goal.detailCompletionFooterText(
				at: ModelTestSupport.date(year: 2026, month: 6, day: 12, hour: 12),
				calendar: ModelTestSupport.calendar,
			)
		)

		#expect(String(localized: text) == "Completed this week. Resets in 3 days")
	}

	@Test
	func `Incomplete goal has no detail completion footer`() {
		let goal = makeGoal(progress: .outcome(OutcomeProgress()))

		#expect(
			goal.detailCompletionFooterText(
				at: ModelTestSupport.date(year: 2026, month: 6, day: 11),
				calendar: ModelTestSupport.calendar,
			) == nil
		)
	}
}
