import FirebaseCore
import FirebaseInAppMessaging
import Flutter
import UIKit

/// Hands every Firebase In-App Messaging campaign to Dart instead of drawing it natively.
public class FiamCustomDisplayPlugin: NSObject, FlutterPlugin, FiamHostApi, InAppMessagingDisplay {
  private static let registration = DisplayRegistration()
  private let flutterApi: FiamFlutterApi

  private let session = DisplaySession()
  private let pending = PendingDisplays()

  init(messenger: FlutterBinaryMessenger) {
    flutterApi = FiamFlutterApi(binaryMessenger: messenger)
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = FiamCustomDisplayPlugin(messenger: registrar.messenger())
    FiamHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: plugin)
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    onMain { self.detach() }
  }

  /// Call on the main thread immediately after configuring the default Firebase
  /// app and after each named app. Firebase can reinstall its own UI on any
  /// configuration. This call replaces that UI with the attached Flutter
  /// display or declines early messages as display errors until Dart attaches.
  /// Skip this if the app needs another native display.
  /// Returns false if the default app is missing. Until a successful call or
  /// attachment, Firebase can still show its own UI.
  @discardableResult
  public static func prepareForFlutter() -> Bool {
    guard FirebaseApp.app() != nil else { return false }
    registration.prepare(InAppMessaging.inAppMessaging())
    return true
  }

  private var fiam: InAppMessaging { InAppMessaging.inAppMessaging() }

  func attach() throws {
    session.attach()
    Self.registration.attach(self, to: fiam)
  }

  func detach() {
    session.detach()
    Self.registration.detach(self)
    pending.failAll()
  }

  func triggerEvent(eventName: String) throws {
    fiam.triggerEvent(eventName)
  }

  func setMessagesSuppressed(suppressed: Bool) throws {
    fiam.messageDisplaySuppressed = suppressed
  }

  func setAutomaticDataCollectionEnabled(enabled: Bool) throws {
    fiam.automaticDataCollectionEnabled = enabled
  }

  func impressionDetected(displayId: String) throws {
    guard let entry = pending[displayId] else { return }
    entry.delegate.impressionDetected?(for: entry.message)
  }

  func messageClicked(displayId: String, action: FiamActionKind) throws {
    guard let entry = pending.take(displayId) else { return }
    guard let target = Self.action(for: entry.message, kind: action) else {
      entry.delegate.messageDismissed?(entry.message, dismissType: .typeUserTapClose)
      return
    }
    entry.delegate.messageClicked?(entry.message, with: target)
  }

  func messageDismissed(displayId: String, dismissType: FiamDismissType) throws {
    guard let entry = pending.take(displayId) else { return }
    let type: InAppMessagingDismissType
    switch dismissType {
    case .swipe: type = .typeUserSwipe
    case .click: type = .typeUserTapClose
    case .auto: type = .typeAuto
    case .unknown: type = .unspecified
    }
    entry.delegate.messageDismissed?(entry.message, dismissType: type)
  }

  func displayErrorEncountered(displayId: String, error: FiamDisplayError) throws {
    guard let entry = pending.take(displayId) else { return }
    let code: InAppMessagingDisplayRenderError.Code =
      error == .render ? .unspecifiedError : .imageDataInvalid
    entry.delegate.displayError?(for: entry.message, error: InAppMessagingDisplayRenderError(code) as NSError)
  }

  public func displayMessage(
    _ messageForDisplay: InAppMessagingDisplayMessage,
    displayDelegate: InAppMessagingDisplayDelegate
  ) {
    session.receive { [self] attached in
      guard attached else {
        displayDelegate.displayError?(
          for: messageForDisplay,
          error: InAppMessagingDisplayRenderError(.unspecifiedError) as NSError)
        return
      }
      let displayId = pending.add(messageForDisplay, delegate: displayDelegate)
      let payload = Self.toPigeon(displayId: displayId, message: messageForDisplay)
      Task { @MainActor in
        guard pending[displayId] != nil else { return }
        do {
          try await flutterApi.displayMessage(message: payload)
        } catch {
          guard let entry = pending.take(displayId) else { return }
          entry.delegate.displayError?(
            for: entry.message,
            error: InAppMessagingDisplayRenderError(.unspecifiedError) as NSError)
        }
      }
    }
  }

  private static func action(for message: InAppMessagingDisplayMessage, kind: FiamActionKind)
    -> InAppMessagingAction?
  {
    switch message {
    case let card as InAppMessagingCardDisplay:
      switch kind {
      case .primary:
        return InAppMessagingAction(
          actionText: card.primaryActionButton.buttonText, actionURL: card.primaryActionURL)
      case .secondary:
        guard let button = card.secondaryActionButton else { return nil }
        return InAppMessagingAction(actionText: button.buttonText, actionURL: card.secondaryActionURL)
      case .message:
        return nil
      }
    case let modal as InAppMessagingModalDisplay:
      return InAppMessagingAction(
        actionText: modal.actionButton?.buttonText, actionURL: modal.actionURL)
    case let banner as InAppMessagingBannerDisplay:
      return InAppMessagingAction(actionText: nil, actionURL: banner.actionURL)
    case let image as InAppMessagingImageOnlyDisplay:
      return InAppMessagingAction(actionText: nil, actionURL: image.actionURL)
    default:
      return nil
    }
  }

  private static func argb(_ color: UIColor) -> Int64 {
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    color.getRed(&r, green: &g, blue: &b, alpha: &a)
    func byte(_ v: CGFloat) -> Int64 { Int64((min(max(v, 0), 1) * 255).rounded()) }
    return byte(a) << 24 | byte(r) << 16 | byte(g) << 8 | byte(b)
  }

  private static func button(_ button: InAppMessagingActionButton?, url: URL?) -> FiamAction? {
    guard button != nil || url != nil else { return nil }
    return FiamAction(
      url: url?.absoluteString,
      button: button.map {
        FiamButton(
          text: $0.buttonText, textColor: argb($0.buttonTextColor),
          backgroundColor: argb($0.buttonBackgroundColor))
      })
  }

  static func toPigeon(displayId: String, message: InAppMessagingDisplayMessage) -> FiamMessage {
    var data: [String: String] = [:]
    for (key, value) in message.appData ?? [:] {
      data["\(key)"] = "\(value)"
    }
    let info = message.campaignInfo
    var out = FiamMessage(
      displayId: displayId, campaignId: info.messageID, campaignName: info.campaignName,
      isTestMessage: info.renderAsTestMessage, type: .unsupported, data: data)

    switch message {
    case let card as InAppMessagingCardDisplay:
      out.type = .card
      out.title = card.title
      out.titleColor = argb(card.textColor)
      out.body = card.body
      out.bodyColor = argb(card.textColor)
      out.backgroundColor = argb(card.displayBackgroundColor)
      out.imageUrl = card.portraitImageData.imageURL
      out.landscapeImageUrl = card.landscapeImageData?.imageURL
      out.primaryAction = button(card.primaryActionButton, url: card.primaryActionURL)
      out.secondaryAction = button(card.secondaryActionButton, url: card.secondaryActionURL)
    case let modal as InAppMessagingModalDisplay:
      out.type = .modal
      out.title = modal.title
      out.titleColor = argb(modal.textColor)
      out.body = modal.bodyText
      out.bodyColor = argb(modal.textColor)
      out.backgroundColor = argb(modal.displayBackgroundColor)
      out.imageUrl = modal.imageData?.imageURL
      out.primaryAction = button(modal.actionButton, url: modal.actionURL)
    case let banner as InAppMessagingBannerDisplay:
      out.type = .banner
      out.title = banner.title
      out.titleColor = argb(banner.textColor)
      out.body = banner.bodyText
      out.bodyColor = argb(banner.textColor)
      out.backgroundColor = argb(banner.displayBackgroundColor)
      out.imageUrl = banner.imageData?.imageURL
      out.messageAction = button(nil, url: banner.actionURL)
    case let image as InAppMessagingImageOnlyDisplay:
      out.type = .imageOnly
      out.imageUrl = image.imageData.imageURL
      out.messageAction = button(nil, url: image.actionURL)
    default:
      break
    }
    return out
  }
}

final class StartupDisplay: NSObject, InAppMessagingDisplay {
  func displayMessage(
    _ messageForDisplay: InAppMessagingDisplayMessage,
    displayDelegate: InAppMessagingDisplayDelegate
  ) {
    // Release the SDK's pending message without reporting a view or a dismissal.
    onMain {
      displayDelegate.displayError?(
        for: messageForDisplay,
        error: InAppMessagingDisplayRenderError(.unspecifiedError) as NSError)
    }
  }
}

private func onMain(_ work: @escaping () -> Void) {
  if Thread.isMainThread {
    work()
  } else {
    DispatchQueue.main.async(execute: work)
  }
}

/// Firebase can deliver a campaign on the thread that downloaded its image.
final class DisplaySession: @unchecked Sendable {
  private let lock = NSLock()
  private var attachment: UUID?

  func attach() {
    lock.withLock {
      if attachment == nil { attachment = UUID() }
    }
  }

  func detach() {
    lock.withLock { attachment = nil }
  }

  func receive(_ display: @escaping (Bool) -> Void) {
    // A queued callback belongs to this attachment, even if Dart reattaches before it runs.
    let id = lock.withLock { attachment }
    onMain {
      let attached = self.lock.withLock { id != nil && id == self.attachment }
      display(attached)
    }
  }
}

/// Tracks messages from receipt until Dart or the engine finishes them.
final class PendingDisplays {
  typealias Entry = (message: InAppMessagingDisplayMessage, delegate: InAppMessagingDisplayDelegate)
  private var entries: [String: Entry] = [:]
  private var nextId = 0

  func add(_ message: InAppMessagingDisplayMessage, delegate: InAppMessagingDisplayDelegate) -> String {
    let id = String(nextId)
    nextId += 1
    entries[id] = (message, delegate)
    return id
  }

  subscript(id: String) -> Entry? { entries[id] }

  func take(_ id: String) -> Entry? {
    entries.removeValue(forKey: id)
  }

  func failAll() {
    // A delegate can call back into the plugin while releasing the SDK's next message.
    let unfinished = entries.values
    entries.removeAll()
    for entry in unfinished {
      entry.delegate.displayError?(
        for: entry.message,
        error: InAppMessagingDisplayRenderError(.unspecifiedError) as NSError)
    }
  }
}

protocol DisplayTarget: AnyObject {
  var messageDisplayComponent: InAppMessagingDisplay { get set }
}

extension InAppMessaging: DisplayTarget {}

/// A named Firebase app can replace the default app's display. Remember which
/// engine attached to that SDK instance without keeping the engine alive.
final class DisplayRegistration {
  private weak var target: DisplayTarget?
  private weak var active: InAppMessagingDisplay?

  func prepare(_ messaging: DisplayTarget) {
    if target === messaging, let active {
      messaging.messageDisplayComponent = active
    } else {
      messaging.messageDisplayComponent = StartupDisplay()
    }
  }

  func attach(_ display: InAppMessagingDisplay, to messaging: DisplayTarget) {
    target = messaging
    active = display
    messaging.messageDisplayComponent = display
  }

  func detach(_ display: InAppMessagingDisplay) {
    guard active === display else { return }
    if let target, target.messageDisplayComponent === display {
      target.messageDisplayComponent = StartupDisplay()
    }
    target = nil
    active = nil
  }
}
