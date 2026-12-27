//
//  DebugLaunchArguments.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 6/12/26.
//

#if DEBUG

import Foundation

// MARK: - DebugLaunchArguments

enum DebugLaunchArguments {
	static let screenshotData = "-goaltracker.screenshotData"

	static let initializeCloudKitSchema = "-goaltracker.initializeCloudKitSchema"

	static func shouldInitializeCloudKitSchema(arguments: [String], isRunningTests: Bool) -> Bool {
		!isRunningTests && !arguments.contains(screenshotData) && arguments.contains(initializeCloudKitSchema)
	}

	static var isUsingScreenshotData: Bool {
		ProcessInfo.processInfo.arguments.contains(screenshotData)
	}
}

#endif
