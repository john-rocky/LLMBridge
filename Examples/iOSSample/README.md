# LLMBridge iOS Sample

A SwiftUI iOS app demonstrating LLMBridge with Apple Translation + FoundationModels.

## Requirements

- iOS 26.0+ device or simulator
- Apple Intelligence enabled (Settings → Apple Intelligence & Siri)
- Xcode 16+ (Swift 6)

## Setup

1. **Create a new iOS app in Xcode:**
   - File → New → Project → iOS → App
   - Interface: SwiftUI, Language: Swift
   - Set Deployment Target to iOS 26.0

2. **Add LLMBridge as a Swift Package dependency:**
   - File → Add Package Dependencies…
   - Enter: `https://github.com/john-rocky/LLMBridge.git`
   - Select the `LLMBridge` library product, add it to your app target.

3. **Replace the default sources with the files in `Sources/`:**
   - Drag `LLMBridgeSampleApp.swift` and `ContentView.swift` into your Xcode project
   - Delete (or replace) the auto-generated `App` and `ContentView` files

4. **Run on a device or simulator that supports Apple Intelligence.**
   - First run will trigger language pack downloads (Japanese ↔ English)
   - You may need to approve the download once

## What it demonstrates

- Two `.translationTask` modifiers wired into a single `LLMBridge` instance
- A status banner showing whether translation sessions are ready
- Three modes: text completion, streaming, JSON output (no output translation)
- Inline error display
- Term protection in action — try entering text with `` `inline code` `` or acronyms like `JSON`/`API`/`HTTP`

## Tips

- If you see *"Model is unavailable"*, Apple Intelligence is not enabled or the model has not finished downloading. Check Settings → Apple Intelligence & Siri.
- If translation hangs, the language pack may still be downloading. Check Settings → General → Language & Region → Translation Languages.
- For non-Japanese users, change `userLanguage: .japanese` in `ContentView.swift` to your locale.
