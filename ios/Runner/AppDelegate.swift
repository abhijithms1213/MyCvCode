import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pending: (url: URL, directory: URL, reply: FlutterResult)?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "mycvcode/gmail", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, reply in
      guard call.method == "compose", let self = self else {
        reply(FlutterMethodNotImplemented)
        return
      }
      self.prepareDraft(call.arguments, reply: reply)
    }
  }

  private func prepareDraft(_ arguments: Any?, reply: @escaping FlutterResult) {
    guard pending == nil, let args = arguments as? [String: Any],
          let pdf = args["pdf"] as? FlutterStandardTypedData,
          let name = args["filename"] as? String,
          (name as NSString).lastPathComponent == name, name.hasSuffix(".pdf"),
          let presenter = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?
            .windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      reply(FlutterError(code: "attachment", message: "Cannot save PDF", details: nil))
      return
    }
    var components = URLComponents()
    components.scheme = "googlegmail"
    components.host = "co"
    components.queryItems = ["to", "subject", "body"].map {
      URLQueryItem(name: $0, value: args[$0] as? String)
    }
    components.percentEncodedQuery = components.percentEncodedQuery?
      .replacingOccurrences(of: "+", with: "%2B")
    guard let url = components.url, UIApplication.shared.canOpenURL(url) else {
      reply(FlutterError(code: "gmail", message: "Gmail unavailable", details: nil))
      return
    }
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent(name)
      try pdf.data.write(to: file, options: .atomic)
      let picker: UIDocumentPickerViewController
      if #available(iOS 14.0, *) {
        picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      } else {
        picker = UIDocumentPickerViewController(url: file, in: .exportToService)
      }
      pending = (url, directory, reply)
      picker.delegate = self
      presenter.present(picker, animated: true)
    } catch {
      try? FileManager.default.removeItem(at: directory)
      reply(FlutterError(code: "attachment", message: "Cannot save PDF", details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard let draft = pending else { return }
    pending = nil
    try? FileManager.default.removeItem(at: draft.directory)
    draft.reply(FlutterError(code: "cancelled", message: nil, details: nil))
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let draft = pending else { return }
    pending = nil
    try? FileManager.default.removeItem(at: draft.directory)
    UIApplication.shared.open(draft.url, options: [:]) { opened in
      draft.reply(opened ? nil : FlutterError(code: "gmail", message: "Cannot open Gmail", details: nil))
    }
  }
}
