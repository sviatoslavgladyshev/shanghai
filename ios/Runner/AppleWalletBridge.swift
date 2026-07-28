import PassKit
import Flutter
import UIKit

/// Presents Apple's native add-pass sheet for a downloaded `.pkpass`.
final class AppleWalletBridge: NSObject, PKAddPassesViewControllerDelegate {
  static let channelName = "com.ateno/apple_wallet"

  private var pendingResult: FlutterResult?
  private weak var presenter: UIViewController?

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: AppleWalletBridge.channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call: call, result: result)
    }
  }

  /// Back-compat for older registrar-based registration.
  func register(with registrar: FlutterPluginRegistrar) {
    register(messenger: registrar.messenger())
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      #if targetEnvironment(simulator)
      // Simulator reports canAddPasses() unpredictably; Wallet add never works there.
      result(false)
      #else
      result(PKAddPassesViewController.canAddPasses())
      #endif
    case "addPass":
      #if targetEnvironment(simulator)
      result(
        FlutterError(
          code: "unsupported",
          message: "Apple Wallet cannot add passes in the iOS Simulator. Use a physical iPhone.",
          details: nil
        )
      )
      return
      #else
      guard let args = call.arguments as? FlutterStandardTypedData else {
        result(
          FlutterError(
            code: "invalid_argument",
            message: "Expected .pkpass bytes.",
            details: nil
          )
        )
        return
      }
      addPass(data: args.data, result: result)
      #endif
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func addPass(data: Data, result: @escaping FlutterResult) {
    if pendingResult != nil {
      result(
        FlutterError(
          code: "busy",
          message: "Another Apple Wallet add-pass flow is already in progress.",
          details: nil
        )
      )
      return
    }

    guard PKAddPassesViewController.canAddPasses() else {
      result(
        FlutterError(
          code: "unsupported",
          message: "This device cannot add passes to Apple Wallet.",
          details: nil
        )
      )
      return
    }

    let pass: PKPass
    do {
      pass = try PKPass(data: data)
    } catch {
      result(
        FlutterError(
          code: "invalid_pass",
          message: error.localizedDescription,
          details: nil
        )
      )
      return
    }

    if PKPassLibrary().containsPass(pass) {
      result("already_added")
      return
    }

    guard let controller = PKAddPassesViewController(pass: pass) else {
      result(
        FlutterError(
          code: "presentation_failed",
          message: "Unable to create Apple Wallet add-pass controller.",
          details: nil
        )
      )
      return
    }

    guard let presenter = topViewController() else {
      result(
        FlutterError(
          code: "missing_presenter",
          message: "Unable to find a view controller to present Apple Wallet.",
          details: nil
        )
      )
      return
    }

    pendingResult = result
    controller.delegate = self
    presenter.present(controller, animated: true)
  }

  func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
    controller.dismiss(animated: true) { [weak self] in
      self?.pendingResult?("added_or_dismissed")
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
