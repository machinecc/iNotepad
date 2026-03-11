# Notepad++ mac prototype

A minimal AppKit-based macOS editor prototype implemented with Swift Package Manager.

## Run

```bash
swift run
```

## Current features

- Multi-tab editing (`New Tab`)
- Open multiple files
- Open folder as workspace (sidebar file tree)
- Save / Save As
- Line number gutter
- Basic syntax highlighting (keywords/strings/comments)
- Find / Replace / Replace All (case-insensitive)
- Find in project (`Cmd+Shift+F`) with result jump
- UTF-8 / UTF-16 / ASCII / GB18030-compatible decoding fallback

## Structure

- `Package.swift`: SwiftPM definition
- `Sources/NotepadPPMac/main.swift`: app entry point
- `Sources/NotepadPPMac/AppDelegate.swift`: app/menu setup
- `Sources/NotepadPPMac/MainWindowController.swift`: top-level command handling
- `Sources/NotepadPPMac/TabsViewController.swift`: tab management
- `Sources/NotepadPPMac/EditorViewController.swift`: editor + find/replace behavior
- `Sources/NotepadPPMac/LineNumberRulerView.swift`: line number gutter drawing
- `Sources/NotepadPPMac/WorkspaceBrowserViewController.swift`: workspace tree + project search
- `Sources/NotepadPPMac/SyntaxHighlighter.swift`: regex-based highlighter
- `Sources/NotepadPPMac/TextDocument.swift`: file model + encoding detection
- `Sources/NotepadPPMac/FindBarView.swift`: find/replace UI
