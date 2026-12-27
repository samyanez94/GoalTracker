//
//  GoalTrackerApp.swift
//  GoalTracker
//
//  Created by Samuel Yanez on 5/2/26.
//

import Foundation
import SwiftData
import SwiftUI
import UserNotifications

@main
struct GoalTrackerApp: App {
	@State private var persistence: GoalTrackerPersistence?

	@State private var notificationRouter: GoalNotificationRouter

	init() {
		_persistence = State(
			initialValue: Self.makePersistence()
		)
		let notificationRouter = GoalNotificationRouter()
		UNUserNotificationCenter.current().delegate = notificationRouter
		_notificationRouter = State(initialValue: notificationRouter)
	}

	var body: some Scene {
		WindowGroup {
			if let persistence {
				switch persistence.state {
				case .ready(let modelContainer):
					GoalNavigationView(modelContext: modelContainer.mainContext, notificationRouter: notificationRouter)
						.modelContainer(modelContainer)
				case .failed(let failure):
					GoalPersistenceRecoveryView(
						failure: failure,
						retry: persistence.retry,
					)
				}
			}
			#if DEBUG
			if persistence == nil {
				DebugCloudKitSchemaView()
			}
			#endif
		}
		.commands {
			GoalKeyboardCommands()
		}
	}

	private static var isRunningTests: Bool {
		ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
	}

	private static func makePersistence() -> GoalTrackerPersistence? {
		#if DEBUG
		if DebugLaunchArguments.shouldInitializeCloudKitSchema(
			arguments: ProcessInfo.processInfo.arguments,
			isRunningTests: isRunningTests
		) {
			// Schema initialization runs in isolation without opening the user's store.
			return nil
		}
		if DebugLaunchArguments.isUsingScreenshotData {
			return GoalTrackerPersistence {
				try DebugModelContainerFactory.appStoreScreenshotsContainer()
			}
		}
		#endif

		return GoalTrackerPersistence(isStoredInMemoryOnly: isRunningTests)
	}
}
