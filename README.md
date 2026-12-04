# DiffChecker for macOS

A minimal, native macOS plain-text diff & merge utility built from scratch with SwiftUI and AppKit — zero external dependencies.

![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

![DiffChecker for macOS](assets/screenshot.png)

---

## Download (Ready to Use — No Compilation Needed)

If you just want to use the app without building from source, download **`DiffChecker-macOS.dmg`** from the **[GitHub Releases](../../releases/latest)** page *(macOS 14+ · Apple Silicon)*.

### How to Install
1. Download **`DiffChecker-macOS.dmg`** from [Releases](../../releases/latest) and double-click to open it.
2. Drag **`DiffChecker.app`** into the **`Applications`** shortcut inside the disk image.
3. **First launch:** Because this open-source build is ad-hoc signed (not notarized with a paid Apple Developer ID), macOS Gatekeeper may show a warning the first time you open it. To allow it:
   - **Right-click** (or Control-click) `DiffChecker.app` → **Open** → click **Open** in the dialog.
   - Alternatively, remove the quarantine flag from Terminal:
     ```bash
     xattr -cr /Applications/DiffChecker.app
     ```

---

## Features

- **Smart Word-Level Highlights** — Modified lines are aligned side-by-side so even a single changed, added, or removed word stands out immediately in red (Original) and green (Modified).
- **Bidirectional Merge (`→` / `←`)** — Apply any individual change block from left to right or right to left with a single click in the center gutter, or merge everything at once from the toolbar.
- **Inline Editing in Diff & Merge** — Click any line directly inside the comparison view to edit it on the fly (`Return` to save, `⌥Return` to insert a new line below, `Esc` to cancel), or slide to **Edit Text** (`⌘E`) for full side-by-side plain-text editing.
- **Find Across Both Panes (`⌘F`)** — Search text in both **Diff & Merge** and **Edit Text** modes with live match counts, yellow/orange highlights, `Aa` case sensitivity, and `⌘G` / `⇧⌘G` navigation.
- **Full Undo / Redo (`⌘Z` / `⇧⌘Z`)** — Safely undo or redo merges, inline edits, typing, swaps, pastes, and clears.
- **Live Counters & Instant Tooltips** — Real-time word (`w`) and character (`c`) counters for both panes in the bottom status bar, plus instant hover explanations for every button.
- **Files & Drag-and-Drop** — Drag and drop plain-text files directly onto either pane header, or use Paste, Open, Copy, and Save.
- **Built-in Quick Guide (`?`)** — Click the `?` button in the toolbar anytime for a concise overview of features and shortcuts.

---

## Keyboard Shortcuts

| Action | Shortcut |
| :--- | :--- |
| Switch between **Diff & Merge** and **Edit Text** | `⌘E` |
| Find across both panes | `⌘F` |
| Find Next / Find Previous | `⌘G` / `⇧⌘G` |
| Previous / Next Difference | `⌥↑` / `⌥↓` |
| Swap Original and Modified sides | `⇧⌘X` |
| Undo / Redo | `⌘Z` / `⇧⌘Z` |
| Open Original / Modified file | `⌘O` / `⇧⌘O` |
| Save Original / Modified file | `⌘S` / `⇧⌘S` |
| Save inline line edit / Insert new line below / Cancel | `↩` / `⌥↩` / `Esc` |
| Open DiffChecker Guide | `⇧⌘/` |

---

## Build from Source

### Requirements
- macOS 14.0 (Sonoma) or later
- Swift 6 toolchain (Xcode Command Line Tools or Xcode)

### Build & Package `.app` + `.dmg`
```bash
git clone https://github.com/itsbenigno/diff_checker.git
cd diff_checker
./scripts/build_app.sh
```

This compiles the Release binary, generates the multi-resolution macOS `AppIcon.icns`, and outputs:
- `dist/DiffChecker.app` — ready to run or drag into `/Applications`
- `dist/DiffChecker-macOS.dmg` — compressed disk image with `Applications` shortcut, ready to attach to a GitHub Release

Launch immediately with:
```bash
open dist/DiffChecker.app
```

---

## Project Structure

```text
diff_checker/
├── Package.swift                      # Swift Package manifest (macOS 14+)
├── Sources/
│   ├── DiffEngine/                    # Pure Swift line + word diff & merge library
│   │   ├── DiffModels.swift
│   │   ├── MyersDiff.swift
│   │   ├── WordTokenizer.swift
│   │   └── DiffEngine.swift
│   └── DiffCheckerApp/                # Native SwiftUI + AppKit macOS app
│       ├── DiffCheckerApp.swift
│       ├── DiffViewModel.swift
│       ├── ContentView.swift
│       ├── DiffCompareView.swift
│       ├── SideBySideEditorView.swift
│       ├── FindBarView.swift
│       └── HelpGuideView.swift
├── Tests/
│   └── DiffEngineTests/               # XCTest suite (runnable in Xcode)
├── scripts/
│   ├── generate_icon.swift            # Multi-LOD macOS AppIcon.icns generator
│   └── build_app.sh                   # Release build + .app & .dmg packager
└── LICENSE                            # MIT License
```

---

## License

Copyright (c) 2026 **Benigno Ansanelli**.
Released under the [MIT License](LICENSE).
