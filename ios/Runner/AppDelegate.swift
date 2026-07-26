import Flutter
import StoreKit
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let scanLiveActivityChannel = "com.ateno/scan_live_activity"
  private let subscriptionManagementChannel = "com.ateno/subscription_management"
  private let appleWalletBridge = AppleWalletBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: scanLiveActivityChannel)
    else {
      return
    }
    let channel = FlutterMethodChannel(
      name: scanLiveActivityChannel,
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      ScanLiveActivityManager.shared.handle(call: call, result: result)
    }
    ScanLiveActivityManager.shared.channel = channel

    guard let subscriptionRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: subscriptionManagementChannel
    ) else {
      return
    }

    let subscriptionChannel = FlutterMethodChannel(
      name: subscriptionManagementChannel,
      binaryMessenger: subscriptionRegistrar.messenger()
    )
    subscriptionChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleSubscriptionManagement(call: call, result: result)
    }

    if let walletRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: AppleWalletBridge.channelName
    ) {
      appleWalletBridge.register(with: walletRegistrar)
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    ScanLiveActivityManager.shared.captureDesignLaunch(
      userInfo: response.notification.request.content.userInfo
    )
    completionHandler()
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    ScanLiveActivityManager.shared.captureDesignLaunch(url: url)
    return super.application(app, open: url, options: options)
  }

  private func handleSubscriptionManagement(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "openManageSubscriptions" else {
      result(FlutterMethodNotImplemented)
      return
    }

    guard #available(iOS 15.0, *) else {
      result(
        FlutterError(
          code: "unsupported_ios_version",
          message: "Subscription management requires iOS 15 or later.",
          details: nil
        )
      )
      return
    }

    guard
      let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first
    else {
      result(
        FlutterError(
          code: "missing_window_scene",
          message: "Unable to find a foreground window scene for subscription management.",
          details: nil
        )
      )
      return
    }

    Task {
      do {
        try await AppStore.showManageSubscriptions(in: scene)
        result(nil)
      } catch {
        result(
          FlutterError(
            code: "manage_subscriptions_failed",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }
}
