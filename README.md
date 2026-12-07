# Daybook

A calm homework, grades and schedule app for students who use Canvas. One SwiftUI codebase runs on **iPhone** and **Mac**.

Daybook reads your Canvas account and your device calendar and puts them in one place. There is no server and no account: it talks from your device straight to your school's Canvas.

## Features

- **Homework:** what is due today, this week, overdue or missing, grouped by day, with live countdowns. Tap an assignment to open it in Canvas.
- **Grades:** your current score in every class, an overall average, and a **GPA**, plus a GPA for each class. Letters follow each class's own grade boundaries from Canvas, not one general scale.
  - Classes graded on a **0–4 mastery scale** are averaged, and that average is used as the class's GPA directly.
  - Classes with no posted grade get an **estimate** from their assignment points, marked with a ★. A switch controls whether estimates count toward your GPA.
- **Schedule:** your device calendars laid out **hour by hour**, so every event sits at its real start time and length. Overlapping events share the row, and a live line shows the current time.
- **Made for each device:** a sidebar, keyboard shortcuts and hover effects on Mac, and a tab bar and swipe gestures on iPhone. Light and dark mode both work.

## Quick start

1. Make a Canvas access token (Canvas → Account → Settings → **+ New Access Token**).
2. Open `Daybook.xcodeproj` in Xcode and pick your signing Team and a unique bundle identifier.
3. Run on **My Mac**, your iPhone, or a simulator.
4. Enter your school's Canvas address (like `yourschool.instructure.com`) and paste the token.

The full walkthrough, with troubleshooting, is in **[SETUP.md](SETUP.md)**.

## Requirements

- macOS with Xcode (built and tested with Xcode 26.2)
- iOS 17 or macOS 14 or newer
- A Canvas student account that is allowed to create access tokens

## Privacy

- Your token stays in the device Keychain and is only sent to the Canvas address you enter, over HTTPS.
- Calendar events are read on the device and never uploaded.
- No analytics, no tracking, no third-party services.

## Good to know

- Daybook only shows what the Canvas API returns. Your school may weight grades, hide totals or use its own scale, so treat the numbers as a guide, not an official record.
- GPA is unweighted (every class counts equally) on the standard 4.0 scale. Change the points in `Daybook/Format.swift`.
- It was built against one school's Canvas. Other schools may behave differently, and issues and pull requests are welcome.

## Contributing

Bug reports and pull requests are welcome. Please never include a real access token, or screenshots of real grades, in an issue or pull request.

## License

[MIT](LICENSE)
