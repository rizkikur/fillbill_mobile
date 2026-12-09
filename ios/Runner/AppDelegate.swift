import ContactsUI
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, CNContactPickerDelegate {
  private var contactResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "fillbill/contact_picker",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickPhoneNumber" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self else {
        result(FlutterError(code: "CONTACT_UNAVAILABLE", message: nil, details: nil))
        return
      }
      self.pickPhoneNumber(result: result)
    }
  }

  private func pickPhoneNumber(result: @escaping FlutterResult) {
    guard contactResult == nil else {
      result(FlutterError(code: "CONTACT_PICKER_BUSY", message: nil, details: nil))
      return
    }
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    guard var presenter = window?.rootViewController else {
      result(FlutterError(code: "CONTACT_UNAVAILABLE", message: nil, details: nil))
      return
    }
    while let presented = presenter.presentedViewController {
      presenter = presented
    }

    let picker = CNContactPickerViewController()
    picker.delegate = self
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    picker.predicateForSelectionOfProperty = NSPredicate(format: "key == %@", CNContactPhoneNumbersKey)
    contactResult = result
    presenter.present(picker, animated: true)
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    finishContactPick(nil)
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect property: CNContactProperty) {
    if let phone = property.value as? CNPhoneNumber {
      finishContactPick(phone.stringValue)
    } else {
      finishContactPick(FlutterError(code: "MISSING_PHONE", message: nil, details: nil))
    }
  }

  private func finishContactPick(_ value: Any?) {
    let result = contactResult
    contactResult = nil
    result?(value)
  }
}
