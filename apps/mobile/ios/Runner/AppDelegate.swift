import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var healthBridge: HealthBridge?
  private var pushChannel: FlutterMethodChannel?
  private var deviceToken: String?
  override func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    if var directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
      try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
      var flags=URLResourceValues(); flags.isExcludedFromBackup=true; try? directory.setResourceValues(flags)
    }
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    healthBridge=HealthBridge(messenger:engineBridge.applicationRegistrar.messenger())
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "nourframe/apns", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    pushChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "register" else { result(FlutterMethodNotImplemented); return }
      UIApplication.shared.registerForRemoteNotifications()
      result(self?.deviceToken)
    }
  }
  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: token)
    deviceToken = token.map { String(format: "%02x", $0) }.joined()
    pushChannel?.invokeMethod("token", arguments: deviceToken)
  }
  override func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
    guard userInfo["type"] as? String == "plan_updated", let week = userInfo["week"] as? String, let channel = pushChannel else {
      super.application(application, didReceiveRemoteNotification: userInfo, fetchCompletionHandler: completion)
      return
    }
    channel.invokeMethod("week", arguments: week) { result in completion(result is FlutterError ? .failed : .newData) }
  }
}
