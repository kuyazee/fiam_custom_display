import FirebaseInAppMessaging
import UIKit
import XCTest

@testable import fiam_custom_display

private final class DisplaySpy: NSObject, InAppMessagingDisplayDelegate {
  var errors: [InAppMessagingDisplayMessage] = []

  func displayError(for message: InAppMessagingDisplayMessage, error: Error) {
    errors.append(message)
  }

  func impressionDetected(for message: InAppMessagingDisplayMessage) {
    XCTFail("A message declined at startup has no impression.")
  }

  func messageDismissed(_ message: InAppMessagingDisplayMessage, dismissType: InAppMessagingDismissType) {
    XCTFail("A message declined at startup was never on screen.")
  }
}

private final class FakeDisplay: NSObject, InAppMessagingDisplay {
  func displayMessage(
    _ messageForDisplay: InAppMessagingDisplayMessage,
    displayDelegate: InAppMessagingDisplayDelegate
  ) {
    XCTFail("A display change should never trigger a message.")
  }
}

private final class FakeMessaging: DisplayTarget {
  var messageDisplayComponent: InAppMessagingDisplay = FakeDisplay()
}

final class RunnerTests: XCTestCase {
  func testPrepareAfterNamedAppConfigurationRestoresTheAttachedDisplay() {
    let registration = DisplayRegistration()
    let sdk = FakeMessaging()
    registration.prepare(sdk)
    XCTAssertTrue(sdk.messageDisplayComponent is StartupDisplay)

    // Configuring a named app can reset the default app's display at any time.
    sdk.messageDisplayComponent = FakeDisplay()
    registration.prepare(sdk)
    XCTAssertTrue(sdk.messageDisplayComponent is StartupDisplay)

    let flutter = FakeDisplay()
    registration.attach(flutter, to: sdk)
    sdk.messageDisplayComponent = FakeDisplay()
    registration.prepare(sdk)
    XCTAssertTrue(sdk.messageDisplayComponent === flutter)

    let other = FakeMessaging()
    registration.prepare(other)
    XCTAssertTrue(other.messageDisplayComponent is StartupDisplay)
  }

  func testOnlyTheLastAttachedEngineCanBeRestored() {
    let registration = DisplayRegistration()
    let sdk = FakeMessaging()
    let first = FakeDisplay()
    let second = FakeDisplay()
    registration.attach(first, to: sdk)
    registration.attach(second, to: sdk)
    registration.detach(first)
    sdk.messageDisplayComponent = FakeDisplay()
    registration.prepare(sdk)
    XCTAssertTrue(sdk.messageDisplayComponent === second)

    let native = FakeDisplay()
    sdk.messageDisplayComponent = native
    registration.detach(second)
    XCTAssertTrue(sdk.messageDisplayComponent === native)
    registration.prepare(sdk)
    XCTAssertTrue(sdk.messageDisplayComponent is StartupDisplay)
  }

  func testStartupReleasesEachMessageWithoutAnImpression() {
    let display = StartupDisplay()
    let spy = DisplaySpy()
    for title in ["First", "Second"] {
      let banner = InAppMessagingBannerDisplay(
        campaignName: "Example", titleText: title, bodyText: nil, textColor: .black,
        backgroundColor: .white, imageData: nil, actionURL: nil, appData: nil)
      display.displayMessage(banner, displayDelegate: spy)
      XCTAssertTrue(spy.errors.last === banner)
    }
    XCTAssertEqual(spy.errors.count, 2)
  }
}
