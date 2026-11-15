import Foundation
import UIKit
import UserNotifications

// MARK: - AppDelegate for Push Notifications

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        PushNotificationManager.shared.deviceToken = token
        PushNotificationManager.shared.isRegistered = true
        PushNotificationManager.shared.registerWithBackend(token: token)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[Push] Failed to register: \(error.localizedDescription)")
    }
}

// MARK: - Push Notification Manager

class PushNotificationManager: NSObject, ObservableObject {
    static let shared = PushNotificationManager()

    @Published var deviceToken: String?
    @Published var isRegistered = false

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// Request notification authorization and register for remote notifications
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error = error {
                print("[Push] Permission error: \(error.localizedDescription)")
                return
            }
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }

    /// Send device token + customer info to backend for push registration
    func registerWithBackend(token: String) {
        // Store token so we can re-register once customer info is available
        UserDefaults.standard.set(token, forKey: "deviceToken")

        let name = UserDefaults.standard.string(forKey: "customerName") ?? ""
        let phone = UserDefaults.standard.string(forKey: "customerPhone") ?? ""

        guard !name.isEmpty, !phone.isEmpty else { return }

        Task {
            do {
                try await APIClient.shared.registerDevice(name: name, phone: phone, token: token)
                print("[Push] Device registered with backend")
            } catch {
                print("[Push] Failed to register device: \(error.localizedDescription)")
            }
        }
    }

    /// Called after checkout — ensures the token is registered with customer info
    func ensureRegistered() {
        guard let token = deviceToken ?? UserDefaults.standard.string(forKey: "deviceToken") else { return }
        registerWithBackend(token: token)
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension PushNotificationManager: UNUserNotificationCenterDelegate {
    /// Show banner + sound even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    /// Handle notification tap
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let orderId = userInfo["order_id"] as? String {
            print("[Push] Notification tapped for order: \(orderId)")
        }
        completionHandler()
    }
}
