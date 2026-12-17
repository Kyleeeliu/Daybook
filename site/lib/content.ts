export const features = [
  {
    id: "dashboard",
    title: "Dashboard",
    tint: "clay",
    summary: "Upcoming calendar events and Canvas dates, side by side.",
    body: "Daybook opens on a dashboard. One side is the calendar already on your Mac or iPhone. The other is what’s due in Canvas, including anything overdue.",
    points: [
      "The next week of calendar events",
      "Canvas due dates for the next two weeks",
      "Open an assignment in Canvas, or jump to the full schedule",
    ],
  },
  {
    id: "homework",
    title: "Homework",
    tint: "clay",
    summary: "Everything due in the next two weeks, grouped by day.",
    body: "Daybook groups what Canvas says is due: today, this week, overdue, and missing. Each day is its own list, with a live countdown on work that is still open. Open an assignment and it goes straight to Canvas.",
    points: [
      "Today, this week, overdue, and missing",
      "A countdown while the work is still open",
      "Opens the assignment in Canvas",
    ],
  },
  {
    id: "grades",
    title: "Grades",
    tint: "moss",
    summary: "A score for every class, and one GPA built from them.",
    body: "Each class shows the score Canvas reports. Letters follow that class’s own grade boundaries, so an A can start at a different percent in every course. A percentage class adds the points for its letter. A mastery class adds its 0–4 outcome average. Those points average into one unweighted GPA.",
    points: [
      "Each class keeps its own Canvas scale",
      "Percentage classes and mastery classes share one GPA",
      "Estimates, marked with a star, can be left out of the total",
      "Edit, paste, or import your school’s grading scheme",
    ],
  },
  {
    id: "lessons",
    title: "Modules",
    tint: "gold",
    summary: "Every Canvas module for a class, without the nested menus.",
    body: "Pick a class and Daybook lists its modules in order. The module that matches today opens first. Search finds a page by name, and each item opens in Canvas.",
    points: [
      "One class at a time, modules in the order your teacher posted them",
      "Today’s module opens first when a page names a date",
      "Search across the class, then open the page in Canvas",
    ],
  },
  {
    id: "schedule",
    title: "Schedule",
    tint: "slate",
    summary: "Your calendars, hour by hour.",
    body: "Daybook reads the calendars already on your Mac or iPhone, the same ones Apple’s Calendar uses. Each event sits at its real start time and takes the height of its length. Overlapping events share the row, and a line marks the current time.",
    points: [
      "Hour-by-hour for the next 14 days",
      "School, Google, and other calendars you have added to the device",
      "Events stay on the device",
    ],
  },
] as const;

export const scheme = [
  ["A+, A", "4.0"],
  ["A−", "3.7"],
  ["B+", "3.3"],
  ["B", "3.0"],
  ["B−", "2.7"],
  ["C+", "2.3"],
  ["C", "2.0"],
  ["C−", "1.7"],
  ["D+", "1.3"],
  ["D", "1.0"],
  ["D−", "0.7"],
  ["F", "0.0"],
] as const;

export const shortcuts = [
  ["⌘0", "Dashboard"],
  ["⌘1 – ⌘4", "Homework, Grades, Modules, Schedule"],
  ["⌘R", "Refresh"],
  ["⌘← and ⌘→", "Previous and next day"],
  ["⌘T", "Jump to today"],
] as const;
