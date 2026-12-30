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

final class RunnerTests: XCTestCase {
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
