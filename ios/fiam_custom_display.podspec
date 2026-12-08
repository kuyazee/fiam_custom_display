Pod::Spec.new do |s|
  s.name             = 'fiam_custom_display'
  s.version          = '0.1.0'
  s.summary          = 'Draw Firebase In-App Messaging campaigns with Flutter widgets.'
  s.description      = 'Registers a Firebase In-App Messaging display component that hands each message to Dart.'
  s.homepage         = 'https://github.com/kuyazee/fiam_custom_display'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'kuyazee' => 'https://github.com/kuyazee' }
  s.source           = { :path => '.' }
  s.source_files     = 'fiam_custom_display/Sources/fiam_custom_display/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'firebase_core'
  # Unversioned so CocoaPods takes the Firebase version firebase_core pins.
  s.dependency 'Firebase/InAppMessaging'
  s.platform         = :ios, '15.0'
  s.static_framework = true
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version    = '5.9'
end
