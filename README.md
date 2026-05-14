# MD Preview

A macOS Quick Look plugin that renders Markdown files (`.md`, `.markdown`) as formatted HTML directly in Finder's preview pane. Press Space on any Markdown file and see it rendered — headings, tables, task lists, code blocks, and more — instead of raw text.

> **Note:** This project was generated with [Claude Code](https://claude.ai/claude-code) (Anthropic's AI coding assistant) through an interactive session. The implementation plan, all Swift source files, the JavaScript markdown parser, CSS, and Xcode project configuration were written by AI with iterative debugging guidance from the developer.

---

## Why it exists

macOS has no built-in Quick Look support for Markdown. Most third-party solutions are abandoned or require manual `.qlgenerator` installation. This plugin uses Apple's modern App Extension architecture so it installs like any other app and survives macOS upgrades cleanly.

A secondary motivation was TeXShop (and similar apps) claiming the `.md` UTI, which prevents any preview from rendering. This plugin exports the `net.daringfireball.markdown` UTI directly so it wins the registration race.

---

## What it does

- **Quick Look preview** — Press Space on a `.md` file in Finder to see fully rendered Markdown
- **Finder thumbnails** — `.md` files show a styled card thumbnail with the document title and a body excerpt instead of a generic text icon
- **Supports**: CommonMark, GitHub Flavored Markdown (GFM tables, task lists, strikethrough), YAML/TOML front matter stripping, fenced and indented code blocks, blockquotes, nested lists, inline math (`$...$`, `$$...$$`), relative image paths

---

## How it works

The project contains three targets bundled inside a single macOS app:

### `MDPreview.app` — Host app
Required by macOS's App Extension model. Contains a minimal SwiftUI window with installation instructions. The app itself does nothing — it exists so the system has something to register the extensions against.

### `MDPreviewExtension.appex` — Quick Look Preview Extension
Implements `QLPreviewingController` via the modern `com.apple.quicklook.preview` extension point with `QLIsDataBasedPreview = true`. When the system requests a preview:

1. Swift reads the file (UTF-8, with latin-1 fallback)
2. The content is JSON-encoded for safe embedding in JavaScript
3. An HTML page is assembled with an **embedded, self-contained JavaScript Markdown parser** (~250 lines, no external dependencies) and GitHub-inspired CSS
4. A `QLPreviewReply` carrying the HTML data is returned to the system, which renders it in its own WebView

The JavaScript parser handles the full GFM feature set in a single-pass line-by-line approach for block elements and regex for inline elements. CSS supports automatic light/dark mode via `prefers-color-scheme`.

### `MDThumbnailExtension.appex` — Quick Look Thumbnail Extension
Implements `QLThumbnailProvider` via `com.apple.quicklook.thumbnail`. Reads the file, strips markup, extracts the first heading as a title, and draws a styled card using `NSAttributedString` and Core Graphics — no web rendering needed.

### UTI registration
The host app uses `UTExportedTypeDeclarations` (not `UTImportedTypeDeclarations`) to claim ownership of `net.daringfireball.markdown` and `public.markdown`, which causes macOS to resolve `.md` files to a known UTI rather than the synthetic `com.unknown.md` fallback.

---

## Building with Xcode

### Requirements
- macOS 12.0 or later
- Xcode 14 or later
- An Apple Developer account (free tier works for local development; paid required for notarization)

### Steps

1. **Clone the repo**
   ```bash
   git clone https://github.com/stevenjswanson/md-preview.git
   cd md-preview
   ```

2. **Open in Xcode**
   ```bash
   open "MDPreview.xcodeproj"
   ```

3. **Set your Development Team**
   - Select the `MDPreview` project in the navigator
   - For each of the three targets (`MDPreview`, `MDPreviewExtension`, `MDThumbnailExtension`), go to **Signing & Capabilities** and select your team

4. **Build**
   - Select the **MDPreview** scheme
   - Press `⌘B` (or Product → Build)
   - All three targets build together; the extensions are automatically embedded in the app bundle

5. **Install**
   ```bash
   # Copy to Applications
   cp -R ~/Library/Developer/Xcode/DerivedData/MDPreview-*/Build/Products/Debug/MDPreview.app /Applications/

   # Register the extensions
   pluginkit -a /Applications/MDPreview.app/Contents/PlugIns/MDPreviewExtension.appex
   pluginkit -a /Applications/MDPreview.app/Contents/PlugIns/MDThumbnailExtension.appex

   # Register UTI with Launch Services
   /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f /Applications/MDPreview.app

   # Reset Quick Look daemon and Finder
   qlmanage -r && qlmanage -r cache
   killall Finder
   ```

6. **Verify**
   ```bash
   pluginkit -m -p com.apple.quicklook.preview
   # Should show: com.mdpreview.app.preview
   ```

### Troubleshooting

| Symptom | Fix |
|---|---|
| Preview shows raw text | Another app (e.g. TeXShop) owns the `.md` UTI. Run the `lsregister -f` command above after installing, then restart Finder. |
| Preview window is blank | Extension not registered. Run the `pluginkit -a` commands above. |
| Extension missing from `pluginkit -m` | App may still be in DerivedData. Ensure the `cp -R` step completed and re-run `pluginkit -a`. |
| Changes after rebuild don't appear | Re-run the full install sequence; Quick Look aggressively caches extension bundles. |

---

## Project structure

```
MDPreview.xcodeproj/
MDPreview/                        Host app (SwiftUI)
│  ├── MDPreviewApp.swift
│  ├── ContentView.swift
│  ├── Info.plist                 UTExportedTypeDeclarations for .md UTIs
│  └── MDPreview.entitlements
MDPreviewExtension/               Quick Look preview extension
│  ├── PreviewViewController.swift  QLPreviewProvider + markdown→HTML pipeline
│  └── Info.plist                 com.apple.quicklook.preview, QLIsDataBasedPreview=true
MDThumbnailExtension/             Quick Look thumbnail extension
│  ├── ThumbnailProvider.swift    QLThumbnailProvider + Core Graphics drawing
│  └── Info.plist                 com.apple.quicklook.thumbnail
```
