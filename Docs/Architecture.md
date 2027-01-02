# How the app is built

| Folder | What it does |
|---|---|
| `MyPlanner/index.html` | The planner itself: every page, button and picture. The script block that starts "The connection between this page and the app" swaps Claude's database for the app's files |
| `MyPlanner/*.swift` | The app around the page. `PlannerWebView` shows it, `PlannerStore` answers it and watches iCloud, `PlannerDisk` reads and writes the files, `Walking` reads daily miles from Apple Health |
| `Core/` | The file format, with no Apple-only parts, so it can be tested on its own |
| `Shared/` | The word for the year, passed from the app to the widget through an App Group |
| `PlannerWidget/` | The widget, drawn in SwiftUI |
| `Config/` | Permissions: iCloud, App Group, network. iPhone and iPad have their own file with Apple Health, because a Mac app cannot ask for it |

## Decisions

- **The planner page is reused inside a native app, not rewritten.** It is finished and tested. A page can be rebuilt natively later, one at a time, over the same files.
- **The widget is native**, because Apple's widgets cannot show web pages.
- **One JSON file for each item** (`goals/g1.json`). Two devices only clash if they change the same item. The fields are then combined, and the newest change wins where both changed the same field.
- **Without iCloud** items are kept on the device and join the iCloud folder at the next start with iCloud on. If both have the same item, iCloud's fields win.
- **Names of files are checked** before use, so an imported file cannot write outside the folder.
- **Quests keep no score of their own.** Levels, bosses and achievements are worked out each time from what was logged, so correcting an entry corrects the quests. Only opened boxes are saved. Nothing is ever taken away for a missed day.
- **The road to Mordor** uses 1,779 miles from Bag End to Mount Doom. Miles are saved with each day (`days/<date>.json`). Stops marked "about" are estimates.
- **Apple Health is read only**, one number a day, after the owner turns it on. The miles stay in the planner's own files.
- **No accounts, analytics or third-party code.** The only outside request is the book search in Open Library.

## Changing the names

The app id, iCloud container and App Group appear in `Config/`, `Shared/SharedWord.swift` and the project's build settings. Change them together.
