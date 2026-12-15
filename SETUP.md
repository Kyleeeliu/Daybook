# Daybook setup guide

On a Mac, download **Daybook.app.zip** from the [latest release](https://github.com/Kyleeeliu/Daybook/releases/latest), unzip it, and move **Daybook** to Applications. The first open needs a right-click → **Open**, then **Open** again, because the app is not from the App Store. This guide is the longer version: creating the Canvas token, building from source, and installing on an iPhone.

You create a Daybook account first. That account stores your Canvas token. The app then talks from your device to your school's Canvas, and reads your calendar from the device itself.

## What you need

| Requirement | Notes |
|---|---|
| A Mac | The downloaded app runs on macOS 14 or newer. Building it yourself needs Xcode. |
| Xcode, only if you build it | Built and tested with Xcode 26.2. Older versions may work but are untested. Install it from the App Store. |
| A Canvas student account | Your school must let students create access tokens (see [Step 1](#step-1-create-a-canvas-access-token)). |
| An Apple ID | A free one is enough to run the app on your own devices. |

The app targets **iOS 17** and **macOS 14** or newer.

## Step 1: Create a Canvas access token

The token is how Daybook proves to Canvas that it is you. Treat it like a password.

1. Log in to Canvas on the web (for example `https://yourschool.instructure.com`).
2. Click **Account**, then **Settings**.
3. Scroll to **Approved Integrations** and click **+ New Access Token**.
4. Set **Purpose** to `Daybook`. Leave the expiry blank, or pick a date if your school requires one.
5. Click **Generate Token** and **copy the token right away**. Canvas only shows it once.

Also note your school's Canvas address, which is the part of the URL before the first `/`, such as `yourschool.instructure.com`. You will enter it in the app.

> **No "New Access Token" button?** Some schools turn off manual tokens for students. If you do not see the button, Daybook cannot connect to that school. Ask your school's Canvas admin whether they can enable it.

## Step 2: Get the code

Skip this step if you downloaded the app from Releases. To build it yourself:

```sh
git clone https://github.com/Kyleeeliu/Daybook.git
cd Daybook
./install
```

`./install` builds the Mac app, puts it in your Applications folder, and opens it. You can skip the signing steps below if that is all you need.

To build from Xcode instead, or to run it on an iPhone, open the project:

```sh
open Daybook.xcodeproj
```

## Step 3: Set up signing in Xcode

Xcode needs to know who you are before it will install an app.

1. In the Xcode sidebar, click the blue **Daybook** project, then the **Daybook** target.
2. Open the **Signing & Capabilities** tab.
3. Tick **Automatically manage signing** and choose your **Team**. If none is listed, add your Apple ID under **Xcode → Settings → Accounts**.
4. Change the **Bundle Identifier** to something unique to you, for example `com.yourname.daybook`. The default belongs to the original author, so Apple will refuse it for your account.

The same target builds for iPhone, iPad and Mac, so you only do this once.

## Step 4: Run it

### On your Mac

1. Pick **My Mac** in the run destination menu at the top of Xcode.
2. Press **Run** (⌘R).

### On your iPhone

1. Plug in your iPhone, unlock it, and tap **Trust** if asked.
2. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode**, then restart when prompted.
3. Pick your iPhone in the run destination menu and press **Run** (⌘R).
4. The first launch may say "Untrusted Developer". Go to **Settings → General → VPN & Device Management**, tap your Apple ID, and tap **Trust**.

With a free Apple ID, apps you install this way stop opening after 7 days. Run it from Xcode again to renew it.

### In the iPhone simulator (no phone needed)

Pick any iPhone simulator in the run destination menu and press **Run**. The simulator works for trying the app, but a signed build is better for the Keychain (see [Troubleshooting](#troubleshooting)).

### From the command line (optional)

Mac:

```sh
xcodebuild -project Daybook.xcodeproj -scheme Daybook \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath .derived build
open .derived/Build/Products/Debug/Daybook.app
```

iPhone simulator (find an ID with `xcrun simctl list devices`):

```sh
xcodebuild -project Daybook.xcodeproj -scheme Daybook \
  -destination 'platform=iOS Simulator,id=<SIMULATOR-ID>' \
  -derivedDataPath .derived-ios CODE_SIGNING_ALLOWED=NO build
```

## Step 5: Create your account

On first launch Daybook asks you to create an account. There are three steps.

1. **Account.** Enter your name, an email, and a password of at least 8 characters. If Daybook sends a confirmation email, open the link, then choose **I've confirmed it**. The page the link opens can be ignored.
2. **Canvas.** Enter your **school's Canvas address**, for example `yourschool.instructure.com`. Pasting a full link is fine. Paste the **access token** from Step 1 and choose **Save and continue**.
3. **Calendar.** Choose **Allow calendar access**, or **Not now**. You can turn it on later from the Schedule page.

If the Canvas step works you land on the Homework page. The token is saved to your account and to this device, so the next sign-in does not ask again. You can sign out any time from the menu in the sidebar (Mac) or the avatar (iPhone). Sign out removes the token from this device. It stays on your account until you replace it.

## Step 6: Allow your calendar

Account creation asks for calendar access. If you skipped it, open the **Schedule** page and click **Allow calendar access**. Daybook then shows every calendar on the device, the same ones Apple's Calendar app uses, laid out hour by hour.

To see a Google, school or other calendar, add the account to your device first:

- **Mac:** System Settings → Internet Accounts → Add Account
- **iPhone:** Settings → Calendar → Accounts → Add Account

If you pressed "Don't Allow" earlier, turn it back on:

- **Mac:** System Settings → Privacy & Security → Calendars → Daybook
- **iPhone:** Settings → Daybook → Calendars

Your calendar is read on the device and never leaves it.

## How Daybook works out your grades

- **Normal classes:** it shows the score Canvas reports.
- **Mastery classes (scored out of 4):** if a class grades by learning outcomes, Daybook averages the outcome scores and shows it as "Mastery 3.40 of 4". That number is the class's **GPA** directly, since it is already on a 4.0 scale. For the percentage and letter shown on the card it is also converted to a percentage (3.40 ÷ 4 = 85%).
- **Estimated grades (★):** if Canvas posts no grade for a class, Daybook totals each assignment group, applies the teacher's drop rules, and uses group weights when the class has them. Ungraded work is left out. These are marked with a star, and a switch on the Grades page decides whether they count toward your GPA. Open a class to see the groups. When Canvas has posted a score, that score stays on the card, and the same view shows what the groups add up to beside it.
- **Each class uses its own grade boundaries.** Canvas can give every class a different scale (for example an A might start at 94% in one class and 87.5% in another). Daybook reads each class's scale from Canvas, so the letter on every card matches that class. Hover over a letter on the Mac to see the full scale. If Canvas can't provide one, Daybook falls back to Canvas's default scale (A 94, A− 90, B+ 87, B 84, B− 80, C+ 77, C 74, C− 70, D+ 67, D 64, D− 61).
- **How a class is counted:** on each class, choose **Percentage** or **Mastery**. Percentage turns the letter into points from your grading scheme. Mastery uses the 0–4 outcome average. Until you choose, a class uses mastery only when Canvas posted no percent. If you pick mastery and Canvas has no outcome scores, that class stays on its percentage.
- **Overall GPA:** the unweighted average of those points, so a mastery class and a percentage class count in the same total. Every class counts equally.
- **Your own scheme:** on the Grades page, choose **Grading scheme**. Edit the rows, paste a table, or import a text, CSV, or JSON file. A row is `letter, minimum percent, points`, for example `A, 94, 4.0` or `A- 3.7`. These points are what a letter is worth. The percent cutoffs are used only when Canvas did not send a scale for that class.

| Letter | Points |
|---|---|
| A+, A | 4.0 |
| A− | 3.7 |
| B+ | 3.3 |
| B | 3.0 |
| B− | 2.7 |
| C+ | 2.3 |
| C | 2.0 |
| C− | 1.7 |
| D+ | 1.3 |
| D | 1.0 |
| D− | 0.7 |
| F | 0.0 |

The table above is the scheme Daybook starts with. Mastery classes can skip it: their 0–4 average is the GPA when the class is counted as mastery. The letter on a mastery card comes from the percentage (3.40 out of 4 is 85%) looked up on that class's scale, so it can differ slightly from the GPA. Your teacher may convert mastery scores differently, and your school may weight classes by credits. These numbers are a guide, not an official record.

## Keyboard shortcuts (Mac)

| Keys | Action |
|---|---|
| ⌘1, ⌘2, ⌘3, ⌘4 | Homework, Grades, Lessons, Schedule |
| ⌘R | Refresh |
| ⌘← and ⌘→ | Previous and next day on Lessons and Schedule |
| ⌘T | Jump to today |

## Troubleshooting

**"Canvas rejected the token."**
The token is wrong, expired or was deleted. Make a new one (Step 1) and paste it again. Check that the address matches the school you logged in to.

**"Enter your school's Canvas address."**
The address field is empty or not a web address. Use the form `yourschool.instructure.com`.

**I have to paste the token again after every build.**
A copy you installed with `./install` keeps the token in a private file when macOS refuses the Keychain, so opening the app again should not ask. Builds signed with a temporary Xcode identity cannot reuse the Keychain item. Sign with your own Team (Step 3) and this stops. Unsigned simulator builds can also fail to save the token at all, with a Keychain error such as `-34018`.

**The schedule is empty.**
Make sure calendar access is allowed (Step 6) and that the account is added on the device. Daybook shows the next 14 days.

**A class shows "No grade posted yet".**
Canvas has no grade and no graded assignments for it yet. It gets a star as soon as something is graded.

**Grades look different from Canvas.**
Canvas can hide totals, weight assignment groups, or use a custom scale. Daybook only uses what the Canvas API returns.

**Xcode says the bundle identifier is not available.**
Change it to something unique (Step 3).

## Your privacy

- The token is saved with your Daybook account, and on the device: in the Keychain, or in a private Application Support file if the Keychain will not take it. Sign out removes the copy on this device. The account keeps it until you replace it.
- It is sent to the Canvas address you entered, over HTTPS, and to your Daybook account.
- There is no analytics or tracking.
- Calendar events are read locally and are not uploaded.
- To remove it from this device, sign out, then delete the app. The account still holds the token until you replace it. You can also delete the token in Canvas under Approved Integrations.

Never commit a token to Git or share a screenshot that shows one.

## Ownership

Daybook is Kyle Liu's software. You may download and use it for yourself. Stealing it, selling it, or labeling it as your own is not allowed.

## Project layout

```
Daybook/
  DaybookApp.swift     App entry point and Mac menu commands
  RootView.swift       Sidebar (Mac), tab bar (iPhone), page switching
  AccountView.swift    Create account, sign in, Canvas token, calendar
  AccountClient.swift  Daybook account requests
  HomeworkView.swift   Homework page
  GradesView.swift     Grades, GPA and the estimate toggle
  ScheduleView.swift   Day strip, side panel and schedule page
  LessonsView.swift    What each class is covering, by day
  LessonPlan.swift     Which Canvas pages belong to which day
  DayTimeline.swift    The hour-by-hour timeline layout
  CanvasClient.swift   Canvas API calls (courses, planner, mastery, points)
  SchoolCalendar.swift Calendar reading with EventKit
  AppModel.swift       App state shared by all pages
  Keychain.swift       Secure token storage
  Format.swift         Dates, letters and GPA points
  GradeMath.swift      Assignment-group totals, weights and drop rules
  Theme.swift          Colors and animation settings
  Components.swift     Shared interface pieces
```

Next: see the [README](README.md) for an overview.
