<p align="center">
  <img src="docs/images/icon.png" width="96" alt="Tods">
</p>

<h1 align="center">Tods</h1>

<p align="center">
  A minimalist, calm to-do list for iPhone and Mac, in the style of a native Apple app.<br>
  Built to work hand in hand with your AI agent.
</p>

<p align="center">
  <img alt="iOS 17+" src="https://img.shields.io/badge/iOS-17%2B-black">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-orange">
  <a href="LICENSE.md"><img alt="License: PolyForm Noncommercial 1.0.0" src="https://img.shields.io/badge/license-PolyForm%20Noncommercial-blue"></a>
</p>

<p align="center">
  <img src="docs/images/iphone.jpg" height="460" alt="Tods on iPhone">
  &nbsp;
  <img src="docs/images/mac.jpg" height="460" alt="Tods on Mac">
</p>

## Why Tods

Tods is a minimalist, calm to-do list for iPhone and Mac, designed in the style of a native Apple app. It's built to work hand in hand with an AI agent. Connect Claude, ChatGPT or any assistant that speaks MCP, and let it add tasks, plan your day, sort lists and check things off for you, in plain language. Ask it "what's on my plate today?", "move everything about the trip into a new list" or "turn these meeting notes into tasks", and the changes appear on your iPhone and Mac within seconds.

The app itself stays quiet. Most to-do apps keep adding things: due dates, reminders, badges, streaks, templates. Tods goes the other way: lists, steps and My Day, in a window that looks like it shipped with your Mac. No onboarding, no accounts, no notifications nagging you. You or your agent write the task down, and you get back to work.

## Features

**Driven by your AI agent**
- A built-in MCP connector for Claude, ChatGPT and other assistants: they can read your lists and add, edit, move, complete or restore tasks and steps.
- Every change an agent makes syncs to all your devices within seconds, and anything it deletes can be restored.
- Share a single task with an agent through a private link that opens that task and nothing else.

**Lists that stay out of the way**
- Lists and folders of lists, tasks with steps and a note.
- Star a task to see it in **Important**.
- **My Day** is a short list for today that never resets on its own: a task stays until you finish it or take it off.
- Section headings inside a list: start a task with `#` and it becomes a heading, like "To Do" or "Think About".
- Search across all lists.

**Native on iPhone and Mac**
- One SwiftUI codebase, designed separately for each screen: a sidebar and a detail pane on Mac, a single column on iPhone.
- Drag to reorder lists and steps, swipe actions on iPhone, ⌘N for a new task and ⌘Z to undo on Mac.
- Lock the app with Face ID or Touch ID.

**Your data, your server**
- Tasks live on your devices and sync through a small server you run on Vercel. No third-party accounts.
- Edits merge field by field, so changes made on two devices at once both survive.
- Nothing is ever lost: deletions can be undone, and daily backups are kept on every device and on the server.

## Screenshots

<table>
  <tr>
    <td><img src="docs/images/mac-list.jpg" alt="A list with sections and a completed task"></td>
    <td><img src="docs/images/mac-detail.jpg" alt="Task details with steps"></td>
  </tr>
  <tr>
    <td><img src="docs/images/mac-search.jpg" alt="Search"></td>
    <td><img src="docs/images/mac-lock.jpg" alt="Locked with Touch ID"></td>
  </tr>
</table>

## What's inside

| Folder | Contents |
| --- | --- |
| `Tods/`, `Tods.xcodeproj` | The SwiftUI app: one codebase for iPhone (iOS 17+) and Mac (macOS 14+). |
| `backend/` | Vercel Functions: `POST /api/sync` for the app, `/api/mcp/<token>` for the connector, `/api/share/<id>` for task links, `/api/version`. |
| `scripts/` | The end-to-end sync test and TestFlight scripts. |
| `.github/workflows/` | Builds, tests, TestFlight and server releases. |

## How it works

- Everything is stored as records of one shape (`group`, `list`, `task`, `step`). Every field of a record has its own timestamp, and the server merges edits field by field: rename a task on the phone and star it on the Mac, and both changes survive.
- The app always works on its local copy, so it is instant and keeps working without a connection. Changes are queued and sent at the first chance: right after an edit, when the network comes back, when the app opens. While the server is unreachable, the app retries with a growing delay.
- The server keeps its state in Postgres (`DATABASE_URL` or `POSTGRES_URL`). Without a database it keeps it in a single private Vercel Blob.

## Data safety

- The server never erases anything: deleted items are marked and can be restored (the `recover` tool in the connector).
- Once a day, on the first change, the server saves a full snapshot in Postgres and a copy in Vercel Blob, and keeps them for 90 days.
- Each device saves a daily copy of its file (kept for 30 days) and restores from it if the main file is damaged.
- If the server loses its data, any device uploads it back on its next sync.

## Running your own server

1. Create a Vercel project with `backend/` as its root and connect Postgres (or Vercel Blob).
2. Set the environment variables `APP_TOKEN` (for the app and task links) and `MCP_TOKEN` (for the connector).
3. Connect the app: open a link like `tods://setup?url=<server address>&token=<APP_TOKEN>` on the device, or paste it into Settings → Connection Code.
4. For Claude or ChatGPT, add a connector with the address `https://<server address>/api/mcp/<MCP_TOKEN>`.

`DEMO_SEED=1` fills an empty server with sample tasks (this is how the demo server for App Review is set up).

## Tests and CI

- On every push, GitHub Actions builds the app for iOS and macOS.
- The full pre-release check is started by hand (the "Build" workflow): screenshots of every screen on iPhone and Mac (branches `ci-shots`, `ci-mac`), the end-to-end test `scripts/e2e.sh`, and the server tests.
- `scripts/e2e.sh` runs two real app processes (a "phone" and a "Mac") against a local server: offline edits, field merges, delete versus edit, server data loss, a damaged local file.
- `backend/test/sync.test.mjs` tests the server logic on Postgres.
- `server-release.yml` runs the server tests and publishes a `server-v<version>` release.

## TestFlight

`.github/workflows/testflight.yml` is started by hand. It needs the secrets `ASC_ISSUER_ID`, `ASC_KEY_ID`, `ASC_KEY_P8` and `APPLE_TEAM_ID`.

## License

The source code is available under the [PolyForm Noncommercial License 1.0.0](LICENSE.md).

- You may use it for yourself, study the code, change it, build your own copy and run your own server for personal, educational, research or other noncommercial purposes.
- You may not use it commercially, including selling the app or copies of it, building it into a paid product or service, or using it in the work of a for-profit company.

For a commercial license, contact the author through [GitHub](https://github.com/andneiman).
