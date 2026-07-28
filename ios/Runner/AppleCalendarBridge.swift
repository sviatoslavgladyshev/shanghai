import EventKit
import EventKitUI
import Flutter
import UIKit

/// Presents the system Calendar event editor so the user can confirm and
/// choose which calendar to save into (no ICS share-sheet detour).
final class AppleCalendarBridge: NSObject, EKEventEditViewDelegate {
  static let channelName = "com.ateno/apple_calendar"

  private var pendingResult: FlutterResult?
  private let store = EKEventStore()

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: AppleCalendarBridge.channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call: call, result: result)
    }
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "presentEvent":
      guard let args = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "invalid_argument",
            message: "Expected event fields map.",
            details: nil
          )
        )
        return
      }
      presentEvent(args: args, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func presentEvent(args: [String: Any], result: @escaping FlutterResult) {
    if pendingResult != nil {
      result(
        FlutterError(
          code: "busy",
          message: "Another Calendar flow is already in progress.",
          details: nil
        )
      )
      return
    }

    requestAccess { [weak self] granted, error in
      DispatchQueue.main.async {
        guard let self else { return }
        guard granted else {
          result(
            FlutterError(
              code: "denied",
              message: error?.localizedDescription
                ?? "Calendar access was denied.",
              details: nil
            )
          )
          return
        }

        guard let presenter = self.topViewController() else {
          result(
            FlutterError(
              code: "missing_presenter",
              message: "Unable to find a view controller to present Calendar.",
              details: nil
            )
          )
          return
        }

        let event = EKEvent(eventStore: self.store)
        event.title = args["title"] as? String
        event.notes = args["notes"] as? String
        event.location = args["location"] as? String
        if let startMs = args["startMs"] as? NSNumber {
          event.startDate = Date(timeIntervalSince1970: startMs.doubleValue / 1000.0)
        }
        if let endMs = args["endMs"] as? NSNumber {
          event.endDate = Date(timeIntervalSince1970: endMs.doubleValue / 1000.0)
        }
        event.calendar = self.store.defaultCalendarForNewEvents

        let controller = EKEventEditViewController()
        controller.eventStore = self.store
        controller.event = event
        controller.editViewDelegate = self

        self.pendingResult = result
        presenter.present(controller, animated: true)
      }
    }
  }

  private func requestAccess(completion: @escaping (Bool, Error?) -> Void) {
    if #available(iOS 17.0, *) {
      store.requestWriteOnlyAccessToEvents(completion: completion)
    } else {
      store.requestAccess(to: .event, completion: completion)
    }
  }

  func eventEditViewController(
    _ controller: EKEventEditViewController,
    didCompleteWith action: EKEventEditViewAction
  ) {
    controller.dismiss(animated: true) { [weak self] in
      switch action {
      case .saved:
        self?.pendingResult?("saved")
      case .canceled:
        self?.pendingResult?("canceled")
      case .deleted:
        self?.pendingResult?("deleted")
      @unknown default:
        self?.pendingResult?("canceled")
      }
      self?.pendingResult = nil
    }
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var controller = window?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }
}
