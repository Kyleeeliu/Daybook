# Daybook

A calm homework, grades and schedule app for students who use Canvas. One SwiftUI codebase runs on **iPhone** and **Mac**.

Daybook reads your Canvas account and your device calendar and puts them in one place. You create a Daybook account first. That account stores your Canvas token, and the app reads your calendar on the device.

## Features

- **Homework:** what is due today, this week, overdue or missing, grouped by day, with live countdowns. Tap an assignment to open it in Canvas.
- **Grades:** your current score in every class, and one **GPA** built from them. Letters follow each class's own grade boundaries from Canvas, not one general scale.
  - Each class is **Percentage** or **Mastery**. A percentage class adds the points for its letter. A mastery class adds its 0–4 outcome average. Those points average into the total GPA together.
  - GPA points come from a grading scheme you can edit, paste, or import (`A, 94, 4.0`). A class's own Canvas scale still chooses the letter when Canvas sends one.
  - Classes with no posted grade get an **estimate** from their assignment groups, including weights and drop rules, marked with a ★. A switch controls whether estimates count toward your GPA. Open a class to see each group.
- **Schedule:** your device calendars laid out **hour by hour**, so every event sits at its real start time and length. Overlapping events share the row, and a live line shows the current time.
- **Lessons (beta):** the classes that meet on the day you pick. When Canvas has a page for that day, the card leads with the topic. A class with no page still shows, with its time.
- **Made for each device:** a sidebar, keyboard shortcuts and hover effects on Mac, and a tab bar and swipe gestures on iPhone. Light and dark mode both work.

## Install on a Mac

Download **Daybook.app.zip** from the [latest release](https://github.com/Kyleeeliu/Daybook/releases/latest). Unzip it, and move **Daybook** into your Applications folder. The first time you open it, macOS will refuse because the app is not from the App Store: right-click the app, choose **Open**, then choose **Open** again.

Then, in Canvas, go to Account → Settings → **+ New Access Token**, and paste that token into the app with your school's address (`yourschool.instructure.com`). If you do not see **New Access Token**, your school has turned tokens off and Daybook cannot connect.

To build it yourself instead, Xcode has to be installed (the App Store copy is fine). You do not have to open the project.

```sh
git clone https://github.com/Kyleeeliu/Daybook.git
cd Daybook
./install
```

The first build takes a few minutes. Daybook lands in your **Applications** folder and opens. `./package` builds the same app and writes `dist/Daybook.app.zip`, which is the file attached to a release.

Putting it on an iPhone still uses Xcode. The click-by-click version of both, plus troubleshooting, is in **[SETUP.md](SETUP.md)**.

## Requirements

- macOS with Xcode (built and tested with Xcode 26.2)
- iOS 17 or macOS 14 or newer
- A Canvas student account that is allowed to create access tokens

## Privacy

- Your Daybook password and Canvas token are saved with your account. The token is also kept in the Keychain on this device (or a private Application Support file, if macOS will not accept the Keychain entry). It is sent to the Canvas address you enter, over HTTPS, and to your account so a later sign-in can restore it. Sign out removes it from this device. It stays on the account until you replace it.
- Calendar events are read on the device and never uploaded.
- No analytics, no tracking, no third-party services.

## Good to know

- Daybook only shows what the Canvas API returns. Your school may weight grades, hide totals or use its own scale, so treat the numbers as a guide, not an official record.
- GPA is unweighted (every class counts equally). The Grades page starts from a standard 4.0 scale, and **Grading scheme** replaces it with your school's points.
- It was built against one school's Canvas. Other schools may behave differently, and issues and pull requests are welcome.

## Contributing

Bug reports and pull requests are welcome. Please never include a real access token, or screenshots of real grades, in an issue or pull request.

## License

Copyright © 2026 Kyle Liu.

You may download and use Daybook for yourself. Stealing it, selling it, or labeling it as your own is not allowed. The full notice is in [LICENSE](LICENSE).
