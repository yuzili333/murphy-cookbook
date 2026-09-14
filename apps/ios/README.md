# Murphy's Cookbook for iPad

Native SwiftUI client for the existing Murphy's Cookbook API. The web client and the `/cookbook-video-config` operations page remain unchanged.

## Requirements

- Xcode 26.x with the iOS 26 SDK
- iOS/iPadOS deployment target 18.0+
- XcodeGen (the checked-in `.xcodeproj` is generated from `project.yml`)
- The existing Node service running on port 3001 for Debug builds

## Generate and run

```bash
cd apps/ios
xcodegen generate
open MurphyCookbook.xcodeproj
```

The shared Xcode Run scheme automatically starts the local API on port 3001 for Debug builds. You can also start it manually from the repository root:

```bash
pnpm run dev:server
```

The Debug API endpoint is configured in `Config/Debug.xcconfig`. Change it to the Mac's LAN address when testing on a physical iPad. Set the production HTTPS endpoint in `Config/Release.xcconfig` before producing a release build.

## Targets

- `MurphyCore`: Codable domain models, API/SSE client, SwiftData repositories, image and intent handoff stores.
- `MurphyIntents`: Add Ingredients, Find Recipes, Open Saved Recipe, `RecipeEntity`, and App Shortcuts.
- `MurphyCookbook`: SwiftUIX app shell, Exyte Chat conversation, streaming Markdown, media, speech, settings, and onboarding UI.
- `MurphyCookbookTests`: Core-to-Exyte message adapter coverage.
- `MurphyCoreTests` and `MurphyCookbookUITests`: persistence, parser, decoding, settings, Intent, sidebar, rotation, and onboarding coverage.

## Layout contract

- The app opens in `NavigationSplitView` detail-only mode so messages and the floating composer are the visual focus.
- The system sidebar exposes new conversation, search, selection, and deletion for local history.
- Language and Pinyin are available only from the native Settings form opened by the toolbar gear or `⌘,`.
- Favorites remain in the repository and App Intent routing, but are not exposed in the main Agent interface.

## Package compatibility note

`SwiftUIX 0.3.1` and `Exyte Chat 3.3.0` resolve from their upstream tags. The checked-in `Packages/SwiftStreamingMarkdown` directory contains the upstream `v0.7.0` source with only its `@Equatable` macro optimization removed. The upstream tag combines a stable package release with revision dependencies, and Xcode 26.2 links that macro as an iOS binary; the local SPM patch preserves the public streaming Markdown API while making Debug, Release, and Simulator tests reproducible.

The first prototype intentionally does not migrate Safari localStorage, add CloudKit/account sync, or ship the web-only video administration page.
