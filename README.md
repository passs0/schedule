<p align="center">
  <img src="assets/icon_mac.png" width="160" height="160" alt="Schedule Icon" />
</p>

<h1 align="center">Schedule</h1>

<p align="center">
  A native macOS project scheduling app with plain-English dependencies, Gantt charts, and formula-driven Excel/Numbers export.
</p>

<p align="center">
  <a href="https://github.com/passs0/schedule/releases/latest"><img src="https://img.shields.io/github/v/release/passs0/schedule?label=Latest%20Release&color=007AFF" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-15.0%2B%20%7C%20Apple%20Silicon-black?logo=apple" alt="macOS 15.0+" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License" /></a>
</p>

<p align="center">
  <img src="assets/preview_welcome.png" width="600" alt="Schedule Welcome" />
  <br/><br/>
  <img src="assets/preview.png" width="760" alt="Schedule" />
</p>

---

## What it does

- **Welcome & templates** — Launch into a compact Welcome window to open recent projects, import existing files, or click **New Document…** (`Return`) to start from **Blank**, **Hardware Product Launch**, **Software & Firmware Release**, **System Cutover & Migration**, or **Compliance & Lab Certification** (or press `⌘N` inside a workspace for **New Project…**).
- **Forward & backward scheduling** — Schedule forward from a project start date or work backwards from a target finish date to see when each task must begin.
- **Plain-English dependencies** — Express relationships naturally (like `After Architecture Freeze`, `After Schematic Capture +2d`, or `2d after Schematic Capture starts`) with full Finish-to-Start, Start-to-Start, Finish-to-Finish, Start-to-Finish, and lag support.
- **List, Split, and Gantt views** — Edit hierarchical WBS task lists alongside an interactive timeline with synchronized Split View scrolling, native toolbar search, `Days` / `Weeks` / `Months` / `Quarters` scales, and `⌘Z` / `⇧⌘Z` Undo/Redo.
- **Interactive Gantt editing & Critical Path** — Drag task bars to reschedule with a floating date/duration HUD, use the hover resize grip to adjust duration, drag from the bar-edge link port to connect tasks directly, and toggle **Critical Path** focus mode to dim non-critical tasks and connectors.
- **One-click baselines & per-task deadlines** — Capture snapshots directly from the Gantt **Baseline** menu (or save named versions from the sidebar), compare revisions side-by-side, overlay ghost baseline tracks with inline slippage and ahead indicators, and set optional per-task deadlines with late-task warnings.
- **Working calendars & holidays** — Customize working days per task, owner/team, or project and import regional or team holidays from Apple Calendar or `.ics` feeds.
- **Microsoft Project `.mpp` / `.xml` & spreadsheet import** — Import binary Microsoft Project `.mpp` files (MPP14+ / Project 2010 and later), import/export MSPDI `.xml` files, or import task lists from `.xlsx`, `.csv`, and `.tsv` files with hierarchy preserved.
- **Presentation & spreadsheet export** — Export lossless vector **PDF** (`.pdf`) for Keynote, `@2x` **PNG** (`.png`) for slides and the web, live-formula **Excel** (`.xlsx`) workbooks, native **Apple Numbers** (`.numbers`) documents, or Microsoft Project **XML** (`.xml`).
- **Bilingual interface & in-app updates** — Switch between English and Traditional Chinese (Taiwan) in Settings (`⌘,`), and update directly from GitHub Releases via **Schedule → Check for Updates…** with automatic DMG installation and relaunch.

## How it compares

| Capability | Schedule | Microsoft Project | OmniPlan | Merlin Project | GanttProject |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Native macOS SwiftUI app** | **Yes** (macOS 15+) | No (Windows / Web) | Yes (AppKit) | Yes (AppKit) | No (Java) |
| **Forward & backward scheduling** | **Yes** | **Yes** | **Yes** | **Yes** | No |
| **Plain-English dependencies** | **Yes** (`After X +2d`) | No (IDs / codes) | Partial | Partial | No (IDs / dialogs) |
| **Critical Path & `.ics` calendars** | **Yes** | **Yes** | **Yes** | **Yes** | Partial |
| **Inline baselines, deadlines & diff** | **Yes** | **Yes** | **Yes** | **Yes** | Partial |
| **Formula-driven `.xlsx` / `.numbers`** | **Yes** | Static export | No formulas | No formulas | CSV / static |
| **MS Project `.xml` (MSPDI) interop** | **Yes** | **Yes** | Pro only | **Yes** | **Yes** |
| **Direct binary `.mpp` import** | **Yes** (MPP14+) | **Yes** | Pro only | **Yes** | Partial |
| **Resource leveling & cost tracking** | No | **Yes** | **Yes** | **Yes** | Basic |
| **Price** | **Free / Open source** | Subscription | Paid | Subscription | Free / Open source |

**Where Schedule falls short:**
- **MPP14+ binary scope** — Direct `.mpp` import supports Project 2010 and later (MPP14+); legacy pre-2010 or encrypted `.mpp` files must be exported from Microsoft Project via *File → Save As → XML Format (`.xml`)* first.
- **No resource leveling or cost/budget tracking** — Schedule focuses on tasks, dependencies, calendars, milestones, and timelines rather than staff allocation or earned-value accounting.
- **Single-user local documents** — Saves `.schedule` files locally with no real-time cloud co-editing.
- **macOS 15+ only** — Native `.numbers` export also requires Apple Numbers to be installed (though `.xlsx` exports work standalone and open cleanly in Numbers).

## Install

Download **`schedule-v1.2.0.dmg`** from [Releases](https://github.com/passs0/schedule/releases/latest) and drag `Schedule.app` to `/Applications`.

To build from source on macOS 15+:

```zsh
git clone https://github.com/passs0/schedule.git && cd schedule
chmod +x scripts/build_app.sh
./scripts/build_app.sh
```

## Credits

- Binary Microsoft Project (`.mpp` / MPP14+) parsing in [`MPPBinaryParser.swift`](Sources/ScheduleCore/Interop/MPPBinaryParser.swift) is ported from [`msp-export`](https://github.com/andrewbergsma/msp-export) by Andrew Bergsma (MIT License).

Built with [Google Antigravity](https://antigravity.google) — 100% AI-written code and UI, steered and tested by hand.

## License

[MIT](LICENSE)
