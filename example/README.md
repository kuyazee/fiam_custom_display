# fiam_custom_display example

One screen with one button that fires the custom trigger `example_trigger`.

## Run it

From `example/`, add the Firebase config files and run the app:

```sh
flutterfire configure
flutter run
```

In the Firebase console, create an In-App Messaging campaign with trigger `example_trigger`
(a custom event) and press the button.

Add custom data `layout` = `sheet` to the campaign to see the bottom sheet layout in
[`lib/main.dart`](lib/main.dart); without it the example uses `FiamDefaultMessage`.

All code is in [`lib/main.dart`](lib/main.dart).
