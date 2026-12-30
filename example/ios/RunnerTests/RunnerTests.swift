import FirebaseInAppMessaging
import UIKit
import XCTest

@testable import fiam_custom_display

private final class DisplaySpy: NSObject, InAppMessagingDisplayDelegate {
  var errors: [InAppMessagingDisplayMessage] = []
  var onError: (() -> Void)?

  func displayError(for message: InAppMessagingDisplayMessage, error: Error) {
    errors.append(message)
    onError?()
  }

  func impressionDetected(for message: InAppMessagingDisplayMessage) {
    XCTFail("A declined message has no impression.")
  }

  func messageDismissed(_ message: InAppMessagingDisplayMessage, dismissType: InAppMessagingDismissType) {
    XCTFail("A declined message has no dismissal.")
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

  @MainActor
  func testBackgroundDeliveryCannotCrossAnEngineDetach() {
    let session = DisplaySession()
    session.attach()
    var received = false
    session.receive { received = $0 }
    XCTAssertTrue(received)

    let submitted = DispatchSemaphore(value: 0)
    let handled = expectation(description: "Finish the old callback on the main thread")
    DispatchQueue.global().async {
      session.receive { attached in
        XCTAssertTrue(Thread.isMainThread)
        XCTAssertFalse(attached)
        handled.fulfill()
      }
      submitted.signal()
    }
    XCTAssertEqual(submitted.wait(timeout: .now() + 2), .success)
    session.detach()
    session.attach()
    wait(for: [handled], timeout: 2)
  }

  func testDetachReleasesOnlyUnfinishedMessagesOnce() {
    let pending = PendingDisplays()
    let completed = DisplaySpy()
    let queued = DisplaySpy()
    let open = DisplaySpy()
    let banner = InAppMessagingBannerDisplay(
      campaignName: "Example", titleText: "Offer", bodyText: nil, textColor: .black,
      backgroundColor: .white, imageData: nil, actionURL: nil, appData: nil)
    let clicked = pending.add(banner, delegate: completed)
    XCTAssertNotNil(pending.take(clicked))
    let queuedId = pending.add(banner, delegate: queued)
    let openId = pending.add(banner, delegate: open)
    for spy in [queued, open] {
      spy.onError = {
        XCTAssertNil(pending[queuedId])
        XCTAssertNil(pending[openId])
      }
    }
    pending.failAll()
    pending.failAll()
    XCTAssertTrue(completed.errors.isEmpty)
    XCTAssertEqual(queued.errors, [banner])
    XCTAssertEqual(open.errors, [banner])
    let next = pending.add(banner, delegate: completed)
    XCTAssertNil(pending.take(queuedId))
    XCTAssertNil(pending.take(openId))
    XCTAssertNotNil(pending.take(next))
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
