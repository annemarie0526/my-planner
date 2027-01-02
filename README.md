# My Planner

A 2027 life planner for iPhone, iPad and Mac, with a widget. Everything you type is saved as small files in a **My Planner** folder in your own iCloud Drive.

**This repository is public. It holds the app only, never anyone's planner contents.** Keep it that way: don't put an export of your data in this folder.

## Before you start

- A Mac with Xcode 26 or later.
- A paid Apple Developer Program membership. iCloud does not work with a free account.
- iOS / iPadOS 18 or later, macOS 15 or later.

## Set it up in Xcode (once)

1. In Xcode choose **Integrate > Clone**, pick this repository, and open **MyPlanner.xcodeproj**.
2. Click the blue **MyPlanner** icon at the top of the left column, then the **Signing & Capabilities** tab.
3. Under **Targets**, click **MyPlanner** and choose your **Team**. Do the same for **PlannerWidget**.
4. Still on **MyPlanner**, look at **iCloud**: *iCloud Documents* and the container `iCloud.com.annemarie0526.MyPlanner` should be ticked. Under **App Groups**, `group.com.annemarie0526.MyPlanner` should be ticked, on both targets. If a name is red, press the round arrow beside the list, then **Try Again**.
5. Still on **MyPlanner**, look for **HealthKit** in the same list. If it is missing, press **+ Capability** and add it. The app only reads walking and running distance, for the road to Mordor.
6. At the top of the window choose **My Mac**, or your plugged-in iPhone or iPad, and press the triangle (**Run**). The first time, the iPhone or iPad asks you to turn on Developer Mode in Settings > Privacy & Security.
7. To add the widget: hold an empty spot on the Home Screen, tap **Edit > Add Widget**, and search for **My Planner**.

Run it on each device once. Use the same Apple account everywhere, with iCloud Drive on.

## Bring in a planner from Claude

In the app, open the menu and choose **Bring in my data**, then pick the export file. Items in the file are added. An item with the same id is replaced. Doing it on one device is enough: iCloud carries it to the others.

## Check that it works

1. Add a to-do on one device. It should appear on the others, usually within a minute.
2. Open **Files** (or Finder) > **iCloud Drive** > **My Planner**. You should see folders such as `todos` and `goals`.
3. On the iPhone open **Exercise**, find **The road to Mordor**, tap **Use Apple Health** and allow walking and running distance. Your miles since January 1 should appear, and then on the Mac too.
4. In Xcode press **Command-U** to run the automatic tests. They check reading, saving, merging and importing.

## What works differently from the Claude version

| In Claude | In the app |
|---|---|
| Book details come from a web search by Claude | They come from Open Library, a free public catalog. Only the title and author are sent |
| **Plan my week** asks Claude for you | You copy the request, send it to Claude, and paste the answer back |
| Calendar events are pasted in | The same for now |
| Miles are typed in, or pasted from a chat with Claude | The iPhone or iPad reads them from Apple Health each time the app opens. A day changes only if Health has more miles than are saved. A Mac has no Apple Health, so it shows the miles through iCloud |
| The widget's word is a widget setting | The widget uses the word in the planner. After you change it, open the app once on each device |

The app and the planner in Claude do not share data after the import.

How the pieces fit together: [Docs/Architecture.md](Docs/Architecture.md).
