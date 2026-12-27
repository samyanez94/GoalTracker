extension GoalTrackerSchemaV1 {
	/// SwiftData includes stored properties in the schema even when CodingKeys omits them.
	/// V1 shipped with only the event array, before V2 added firstRecordIndex.
	nonisolated struct OutcomeProgress: Codable {
		var events: [GoalProgressEvent] = []
	}
}
