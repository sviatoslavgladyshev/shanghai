import Flutter
import Foundation
import UIKit
import ActivityKit
import UserNotifications

final class ScanLiveActivityManager { 
  static let shared = ScanLiveActivityManager()

  private init() {}

  private var currentActivityID: String?
  private var pendingDesignLaunch: [String: String?]?

  /// Set once by `AppDelegate` after it creates the Flutter method channel.
  /// Lets this manager push a "a launch is waiting" ping to Dart immediately
  /// when a widget/notification tap is captured while the app is already in
  /// the foreground — `didChangeAppLifecycleState` never fires in that case
  /// (the app was already `resumed`), so without this push Dart would only
  /// pick up the pending launch on the next background/foreground cycle.
  weak var channel: FlutterMethodChannel?

  private static let lastNotifiedKeyDefaultsKey = "ateno.scanActivity.lastNotifiedKey"

  /// Hosts recognized as deep-link actions to hand off to Flutter. Keep this
  /// in sync with `parseDesignLaunch` on Android and `NativeDesignLaunch`
  /// handling in `lib/ui/my_app.dart` — this is the single source of truth
  /// for what `ateno://<host>` URLs this app understands.
  private static let recognizedHosts: Set<String> = ["design-generation", "scan-room"]

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "requestNotificationPermission" {
      requestNotificationPermission(result: result)
      return
    }

    if call.method == "takePendingDesignLaunch" {
      result(takePendingDesignLaunch())
      return
    }

    if call.method == "notify" {
      notify(payload: call.arguments as? [String: Any], result: result)
      return
    }

    guard #available(iOS 16.2, *) else {
      result(nil)
      return
    }

    guard ActivityAuthorizationInfo().areActivitiesEnabled else {
      result(nil)
      return
    }

    guard let payload = call.arguments as? [String: Any] else {
      result(
        FlutterError(
          code: "invalid_args",
          message: "Expected map payload for live activity call",
          details: nil
        )
      )
      return
    }

    switch call.method {
    case "start":
      start(payload: payload, result: result)
    case "update":
      update(payload: payload, result: result)
    case "complete":
      complete(payload: payload, result: result)
    case "dismiss":
      dismiss(result: result)
    case "end":
      end(payload: payload, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func captureDesignLaunch(url: URL?) {
    guard let url, url.scheme == "ateno", let host = url.host,
      Self.recognizedHosts.contains(host)
    else {
      return
    }

    if host == "scan-room" {
      pendingDesignLaunch = ["action": "scan_room", "designId": nil]
    } else {
      let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
      let action = components?.queryItems?.first(where: { $0.name == "action" })?.value
      let designId = components?.queryItems?.first(where: { $0.name == "designId" })?.value
      pendingDesignLaunch = [
        "action": sanitized(action) ?? "open_generation",
        "designId": sanitized(designId),
      ]
    }

    channel?.invokeMethod("pendingDesignLaunchAvailable", arguments: nil)
  }

  func captureDesignLaunch(userInfo: [AnyHashable: Any]) {
    guard let raw = userInfo["ateno_url"] as? String else { return }
    captureDesignLaunch(url: URL(string: raw))
  }

  private func takePendingDesignLaunch() -> [String: String?]? {
    let launch = pendingDesignLaunch
    pendingDesignLaunch = nil
    return launch
  }

  private func requestNotificationPermission(result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        DispatchQueue.main.async { result(true) }
      case .notDetermined:
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case .denied:
        DispatchQueue.main.async { result(false) }
      @unknown default:
        DispatchQueue.main.async { result(false) }
      }
    }
  }

  private func notify(payload: [String: Any]?, result: @escaping FlutterResult) {
    let stage = payload?["stage"] as? String
    let designName = sanitized(payload?["designName"] as? String)
    let designId = sanitized(payload?["designId"] as? String)
    let title: String
    let message: String

    if stage == "done", designId != nil {
      if let designName = designName {
        title = "Your \(designName) is ready"
      } else {
        title = "Your room design is ready"
      }
      message = "Open your new interior concept."
    } else if stage == "failed", designId != nil {
      title = "Your room design needs another try"
      message = "Your original room is saved. Try again when you're ready."
    } else {
      title = payload?["title"] as? String ?? "Ateno update"
      message = payload?["message"] as? String ?? "There is a new update."
    }

    // Dedup: never show the same terminal (done/failed) notification twice for the
    // same design, e.g. when recovery/restore re-syncs after an app relaunch.
    if stage == "done" || stage == "failed" {
      let dedupKey = "\(stage ?? "")|\(designId ?? "")"
      if UserDefaults.standard.string(forKey: Self.lastNotifiedKeyDefaultsKey) == dedupKey {
        result(nil)
        return
      }
      UserDefaults.standard.set(dedupKey, forKey: Self.lastNotifiedKeyDefaultsKey)
    }

    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      let schedule: () -> Void = {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        content.sound = .default
        if let url = self.designURL(action: stage == "failed" ? "retry_generation" : "open_design", designId: designId) {
          content.userInfo = ["ateno_url": url.absoluteString]
        }

        let request = UNNotificationRequest(
          identifier: "scan_update_\(UUID().uuidString)",
          content: content,
          trigger: nil
        )

        center.add(request) { _ in
          result(nil)
        }
      }

      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        schedule()
      case .notDetermined:
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          if granted {
            schedule()
          } else {
            result(nil)
          }
        }
      default:
        result(nil)
      }
    }
  }

  @available(iOS 16.2, *)
  private func start(payload: [String: Any], result: @escaping FlutterResult) {
    let title = payload["title"] as? String ?? "Creating your room design"
    let message = payload["message"] as? String ?? "Preparing your room"
    let progress = payload["progress"] as? Double ?? 0.05
    let stage = payload["stage"] as? String ?? "generating2D"
    let designId = sanitized(payload["designId"] as? String)
    let designName = sanitized(payload["designName"] as? String)
    let progressReliable = payload["progressReliable"] as? Bool ?? false

    let attributes = ScanActivityAttributes(title: title)
    let state = ScanActivityAttributes.ContentState(
      message: message,
      progress: progress,
      stage: stage,
      designId: designId,
      designName: designName,
      progressReliable: progressReliable
    )

    Task {
      do {
        if let existing = currentActivity() {
          await existing.end(dismissalPolicy: .immediate)
          currentActivityID = nil
        }
        let activity = try Activity.request(
          attributes: attributes,
          content: .init(state: state, staleDate: nil),
          pushType: nil
        )
        currentActivityID = activity.id
        result(nil)
      } catch {
        result(
          FlutterError(
            code: "live_activity_start_failed",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }

  @available(iOS 16.2, *)
  private func update(payload: [String: Any], result: @escaping FlutterResult) {
    guard let activity = currentActivity() else {
      result(nil)
      return
    }

    let message = payload["message"] as? String ?? "Preparing your room"
    let progress = payload["progress"] as? Double ?? 0.5
    let stage = payload["stage"] as? String ?? "generating3D"
    let designId = sanitized(payload["designId"] as? String) ?? activity.content.state.designId
    let designName = sanitized(payload["designName"] as? String) ?? activity.content.state.designName
    let progressReliable = payload["progressReliable"] as? Bool ?? activity.content.state.progressReliable
    let nextState = ScanActivityAttributes.ContentState(
      message: message,
      progress: progress,
      stage: stage,
      designId: designId,
      designName: designName,
      progressReliable: progressReliable
    )

    Task {
      await activity.update(ActivityContent(state: nextState, staleDate: nil))
      result(nil)
    }
  }

  /// Terminates the activity immediately. Used for failure/cancellation/idle —
  /// never for a successful completion, which must persist until the user
  /// dismisses it or opens the finished design (see `complete`/`dismiss`).
  @available(iOS 16.2, *)
  private func end(payload: [String: Any], result: @escaping FlutterResult) {
    guard let activity = currentActivity() else {
      result(nil)
      return
    }

    let stage = payload["stage"] as? String ?? "idle"
    let message = payload["message"] as? String ?? ""
    let progress = payload["progress"] as? Double ?? activity.content.state.progress
    let designId = sanitized(payload["designId"] as? String) ?? activity.content.state.designId
    let designName = sanitized(payload["designName"] as? String) ?? activity.content.state.designName
    let progressReliable = payload["progressReliable"] as? Bool ?? activity.content.state.progressReliable
    let finalState = ScanActivityAttributes.ContentState(
      message: message,
      progress: progress,
      stage: stage,
      designId: designId,
      designName: designName,
      progressReliable: progressReliable
    )

    Task {
      await activity.end(
        ActivityContent(state: finalState, staleDate: nil),
        dismissalPolicy: .immediate
      )
      currentActivityID = nil
      result(nil)
    }
  }

  /// Marks the activity as successfully completed, but leaves it running so it
  /// stays visible on the Dynamic Island / Lock Screen until the user dismisses
  /// it or opens the finished design (see `dismiss`). No-op if there is no
  /// activity to update — never creates one, so a user-dismissed activity is
  /// never silently recreated.
  @available(iOS 16.2, *)
  private func complete(payload: [String: Any], result: @escaping FlutterResult) {
    guard let activity = currentActivity() else {
      result(nil)
      return
    }

    let designId = sanitized(payload["designId"] as? String) ?? activity.content.state.designId
    let designName = sanitized(payload["designName"] as? String) ?? activity.content.state.designName
    let finalState = ScanActivityAttributes.ContentState(
      message: "Open your new interior concept.",
      progress: 1.0,
      stage: "done",
      designId: designId,
      designName: designName,
      progressReliable: true
    )

    Task {
      await activity.update(ActivityContent(state: finalState, staleDate: nil))
      result(nil)
    }
  }

  /// Ends a completed activity once the user has actually opened the finished
  /// design — either by tapping the activity/notification or by reaching the
  /// design from elsewhere in the app. No-op if nothing is running.
  @available(iOS 16.2, *)
  private func dismiss(result: @escaping FlutterResult) {
    guard let activity = currentActivity() else {
      result(nil)
      return
    }

    Task {
      await activity.end(activity.content, dismissalPolicy: .immediate)
      currentActivityID = nil
      result(nil)
    }
  }

  /// Looks up the activity by its tracked id, falling back to adopting any
  /// already-running activity of this type (e.g. after the app process was
  /// relaunched and `currentActivityID` was lost). This is what prevents a
  /// second, duplicate Live Activity from being spawned on relaunch.
  @available(iOS 16.2, *)
  private func currentActivity() -> Activity<ScanActivityAttributes>? {
    if let id = currentActivityID,
       let match = Activity<ScanActivityAttributes>.activities.first(where: { $0.id == id }) {
      return match
    }
    guard let existing = Activity<ScanActivityAttributes>.activities.first else {
      return nil
    }
    currentActivityID = existing.id
    return existing
  }

  private func sanitized(_ value: String?) -> String? {
    guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
      return nil
    }
    return trimmed
  }

  private func designURL(action: String, designId: String?) -> URL? {
    var components = URLComponents()
    components.scheme = "ateno"
    components.host = "design-generation"
    var items = [URLQueryItem(name: "action", value: action)]
    if let designId = designId {
      items.append(URLQueryItem(name: "designId", value: designId))
    }
    components.queryItems = items
    return components.url
  }
}
