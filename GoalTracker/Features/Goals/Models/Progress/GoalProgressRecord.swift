import Foundation
import SwiftData

extension GoalTrackerSchemaV2 {
	@Model
	final class GoalProgressRecord {
		var id: UUID = UUID()
		var hidesLegacyEvent: Bool = false
		var historyID: UUID?
		var delta: Double = 0
		var timestamp: Date = Date()
		var goal: Goal?

		init(event: GoalProgressEvent) {
			id = event.id
			delta = event.delta
			timestamp = event.timestamp
		}

		var event: GoalProgressEvent {
			GoalProgressEvent(id: id, delta: delta, timestamp: timestamp)
		}
	}
}

typealias GoalProgressRecord = GoalTrackerSchemaV2.GoalProgressRecord
