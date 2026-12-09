# fiam_custom_display example

One screen with a "Samples" list and a button that fires the custom trigger `example_trigger`.
The samples and the trigger button only appear once Firebase is set up. Without it, the screen says
to run `flutterfire configure`.

## Run it

From `example/`, add the Firebase config files and run the app:

```sh
flutterfire configure
flutter run
```

Under "Samples", tap one of the seven use cases (release, upgrade, feature tip, survey, seasonal,
feature discovery, policy notice) to show a built-in sample message the same way a campaign would, through the same builder. Firebase ignores
the clicks and dismisses from samples, so they do not show up in campaign reports.

In the Firebase console, create an In-App Messaging campaign with trigger `example_trigger`
(a custom event) and press the button.

Add custom data `layout` = `survey` to the campaign to see the survey layout in
[`lib/main.dart`](lib/main.dart); without it the example uses `FiamDefaultMessage`.

All code is in [`lib/main.dart`](lib/main.dart).
