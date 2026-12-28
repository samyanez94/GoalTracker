extension GoalTrackerSchemaV1 {
	/// Keep the original case payloads independent of V2's runtime progress state.
	nonisolated enum GoalProgress: Codable {
		case outcome(OutcomeProgress)
		case measurable(MeasurableProgress)
	}
}
