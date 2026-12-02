import SwiftUI
import UIKit
import UserNotifications
import CloudKit

@main
struct FamilyTimerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await TimerStore.shared.refreshFromCloud() }
            }
        }
    }
}

/// Handles push notifications from iCloud. When someone in the family starts, pauses or stops
/// the timer, iCloud wakes this app so it can fetch the new timer and set its own alerts.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        await TimerStore.shared.refreshFromCloud()
        return .newData
    }

    // Decide how alerts look while the app is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let fromICloud = CKNotification(fromRemoteNotificationDictionary: notification.request.content.userInfo) != nil
        if fromICloud {
            // The app is already on screen, so just update it instead of showing a banner.
            await TimerStore.shared.refreshFromCloud()
            return []
        }
        return [.banner, .sound, .list]
    }
}
