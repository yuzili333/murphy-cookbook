# Murphy’s Cookbook iPad Agent Design QA

## Sources

- Reference: `/Users/yuzili/.codex/generated_images/01a0865f-f2f1-7053-9014-f789bf90f859/exec-2e437da3-77e3-4869-a540-2e87e46f191a.png`
- iPad portrait capture: `apps/ios/Artifacts/iPad-Agent-Portrait.png`
- iPad landscape history capture: `apps/ios/Artifacts/iPad-History-Landscape.png`
- iPad landscape settings capture: `apps/ios/Artifacts/iPad-Settings-Landscape.png`
- Runtime: iPad Pro 13-inch (M5), iPadOS 26.3 Simulator, app deployment target iOS/iPadOS 18.

## Comparison

The selected immersive-conversation composition is preserved: a compact centered Agent identity, one on-demand history control, a restrained trailing action group, a centered conversation column, and a floating media/composer surface. The requested settings action is added beside New Conversation and uses an unmodified system Form sheet.

The native implementation intentionally replaces the reference's decorative haze and oversized custom chrome with semantic system backgrounds, SF Symbols, Dynamic Type, system materials, and NavigationSplitView behavior. This supports dark mode, increased contrast, reduced transparency, pointer, keyboard, and window resizing without creating a web-styled fixed canvas.

## Issues resolved

- P1: Exyte conversation content initially bottom-aligned when the thread was short. The list now uses the top-aligned comments container with reversed adapter input so chronological reading order remains correct.
- P1: The custom history button duplicated NavigationSplitView's system sidebar toggle. The app now uses the single system control.
- P2: Completed recipe messages repeated title and summary content in both Markdown and the native recipe surface. The Markdown owns prose while native controls own metadata, disclosure, speech, learning, and video actions.
- P2: The legacy language selector remained on onboarding. It was removed so language and Pinyin are changed only in Settings.
- P2: Legacy gradient and ingredient emoji helpers were removed from the native UI.

## Verification

- Portrait conversation, landscape sidebar, landscape Settings, and rotation-with-draft captures show no clipping, nested scrolling, persistent third column, or settings duplication.
- UI automation verifies Settings changes apply immediately, the sheet dismisses cleanly, the draft survives rotation, history is on demand, and favorites/preferences are absent from the main screen.
- Remaining difference: the reference uses a soft pink atmospheric background; the implementation keeps a semantic system background as part of the approved iOS-native adaptation.

final result: passed
