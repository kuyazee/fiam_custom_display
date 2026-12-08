// swift-tools-version: 5.9

import PackageDescription

let package = Package(
  name: "fiam_custom_display",
  platforms: [
    .iOS("15.0")
  ],
  products: [
    .library(name: "fiam-custom-display", targets: ["fiam_custom_display"])
  ],
  dependencies: [
    // firebase_core pins the exact Firebase version. This range only sets the floor.
    .package(url: "https://github.com/firebase/firebase-ios-sdk", "12.0.0"..<"14.0.0"),
    .package(name: "FlutterFramework", path: "../FlutterFramework"),
  ],
  targets: [
    .target(
      name: "fiam_custom_display",
      dependencies: [
        .product(name: "FirebaseInAppMessaging-Beta", package: "firebase-ios-sdk"),
        .product(name: "FlutterFramework", package: "FlutterFramework"),
      ]
    )
  ]
)
