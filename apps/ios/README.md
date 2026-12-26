# Murphy's Cookbook for iPhone and iPad

Native SwiftUI client for the Murphy's Cookbook API.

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

The Debug API endpoint is configured in `Config/Debug.xcconfig`. Change it to the Mac's LAN address when testing on a physical device. Release builds use `https://lilicoconut.me/murphy/api/v1` from `Config/Release.xcconfig`.

### Local simulator service

For a simulator session that outlives the terminal, run `pnpm build:server` followed by `sh scripts/ios-api-agent.sh install` from the repository root. This registers the current user's `app.murphycookbook.debug-api` LaunchAgent. It starts at login, listens on `127.0.0.1:3001` only, and reads the project environment at startup. It checks the API every 30 seconds and exits after three consecutive failures so launchd can restart it. The Xcode pre-action waits for the managed API when present.

Use `sh scripts/ios-api-agent.sh status` to check the service. Run `pnpm build:server && sh scripts/ios-api-agent.sh restart` after server code changes. Use `sh scripts/ios-api-agent.sh uninstall` to stop the service and remove the login item before running the development server on the same port.

## Targets

- `MurphyCore`: Codable domain models, API/SSE client, SwiftData repositories, image and intent handoff stores.
- `MurphyIntents`: Add Ingredients, Find Recipes, Open Saved Recipe, `RecipeEntity`, and App Shortcuts.
- `MurphyCookbook`: SwiftUIX app shell, Exyte Chat conversation, streaming Markdown, media, speech, settings, and onboarding UI.
- `MurphyCookbookTests`: Core-to-Exyte message adapter coverage.
- `MurphyCoreTests` and `MurphyCookbookUITests`: persistence, parser, decoding, settings, Intent, sidebar, rotation, and onboarding coverage.

## iPhone

The iPhone client follows the system language on first launch. My kitchen switches between English and Simplified Chinese. The client uses Home, Chat and Cookbooks. The three optional welcome screens configure favorite meal categories and food exclusions. My kitchen edits these preferences and automatic speech. There are no household profiles. Cookbooks includes saved recipes, completed dishes, recent views, a shopping list and awards. Adjust servings in recipe details before adding ingredients. Matching quantities combine, and incompatible units stay on separate lines.

The offline library includes 30 two-serving recipes, 32 pantry items and 70 illustrated steps. The photos in `MurphyCookbook/Resources/Assets.xcassets/PhonePhotos` are original ImageGen illustrations. The catalog and exclusions are in `MurphyCookbook/Phone/PhoneCatalog.swift` and `PhoneMeals.swift`. The local feed uses meal time, a Northern Hemisphere seasonal calendar, selected ingredients and local feedback. Clear learning history removes ratings, recent views, cooking totals and awards, retaining favorites, conversations, progress and food exclusions.

Chat keeps local conversations and media in Application Support and excludes those files from backup. Tap the microphone to dictate or hold it to record a voice note up to 60 seconds. Recording uses mono WAV and sends audio to the transcription endpoint. Selecting a photo sends a re-encoded image for recognition. Each of up to five photos has its own retry state. Confirm ambiguous results before sending. The conversation endpoint receives the last 16 messages, the latest card set, recognized foods, exclusions, confirmed preferences and favorite dish names. The app sends the catalog version. Mastra adds metadata for the 30 bundled recipes to the model input. A matching ID opens the original recipe with its step photos, amounts and timers. Run `bash scripts/export-phone-catalog.sh` after editing the library to refresh both the server and Web catalogs. Local saves, shopping changes and new memories require user action. Delete conversations and manage preferences from the Chat drawer.

Tap a streaming reply’s status to see the public milestones for that request. The counter appears after eight seconds. After twenty seconds, Chat offers local recipes. Switching to local results keeps any partial response in the original conversation. A successful reply folds into an elapsed-time summary. Only completed timelines are stored. Photo and voice imports show their own preparation and recognition activity.

Loss of connectivity uses the local catalog. An online failure offers retry and a separate offline action. Exclusions hide unverified remote recipes, including cached results. Catalog tags cannot account for specific brands, ingredient substitutions or cross-contact. A grown-up should check every package and step.

The four recipe shortcuts keep the original recipe and selected serving count. Chat can render a serving change without regenerating directions. The checklist and shopping list scale numeric amounts from the original quantities. Free text and ranges stay unchanged. When offline, serving changes and shopping confirmation work locally. Substitutions use available local suggestions or explain when an online answer is needed.

Directions opens a swipeable step preview in Chat or on the recipe page. Previewing a later step leaves cooking progress untouched. Start cooking begins at step one or resumes the saved step. Steps that need help show a highlighted action inline. Both speech and the guide skip generic handoff messages.

Cooking saves one active recipe, step and optional timer deadline. Timers count elapsed time while away and display the result on return, without background notifications. A grown-up should review generated directions before cooking. Neither advancing nor resuming requires dismissing a prompt. Ask Murphy streams replies using the current step and the last eight messages in the sheet. Offline tips remain available. Saving a generated recipe downloads its full directions.

Run the shared scheme against an iPhone simulator for `PhoneUITests` and an iPad simulator for the conversation tests. Each interface suite skips the other device family. The following command opts into paid model calls using test food, synthetic transcripts and a bundled tomato photo. It checks the live kitchen, guided cooking, questions, feedback and playback of the two approved videos. Replace the simulator name with an available iPhone if needed.

```bash
cd apps/ios
TEST_RUNNER_MURPHY_LIVE_URL=https://lilicoconut.me/murphy/api/v1 \
  xcodebuild -project MurphyCookbook.xcodeproj -scheme MurphyCookbook \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -parallel-testing-enabled NO test
```

Omit the environment variable for local-only tests. Camera capture, microphone input and permission interactions still need a physical device check.

To exercise a deliberately slow response without model calls, run `node scripts/ios-progress-fixture.mjs` at the repo root in a separate terminal. From `apps/ios`, use the following command. Stop the local fixture after testing.

```bash
TEST_RUNNER_MURPHY_PROGRESS_FIXTURE=http://127.0.0.1:43183/api/v1 \
  xcodebuild -project MurphyCookbook.xcodeproj -scheme MurphyCookbook \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:MurphyCookbookUITests/PhoneUITests/testSlowReplyCanSwitchOffline test
```

## iPad layout contract

- The app opens in `NavigationSplitView` detail-only mode so messages and the floating composer are the visual focus.
- The system sidebar exposes new conversation, search, selection, and deletion for local history.
- Language and Pinyin are available only from the native Settings form opened by the toolbar gear or `⌘,`.
- Favorites remain in the repository and App Intent routing, but are not exposed in the main Agent interface.

## Package compatibility note

`SwiftUIX 0.3.1` and `Exyte Chat 3.3.0` resolve from their upstream tags. The checked-in `Packages/SwiftStreamingMarkdown` directory contains the upstream `v0.7.0` source with only its `@Equatable` macro optimization removed. The upstream tag combines a stable package release with revision dependencies, and Xcode 26.2 links that macro as an iOS binary; the local SPM patch preserves the public streaming Markdown API while making Debug, Release, and Simulator tests reproducible.

The first prototype intentionally does not migrate Safari localStorage, add CloudKit/account sync, or ship the web-only video administration page.
