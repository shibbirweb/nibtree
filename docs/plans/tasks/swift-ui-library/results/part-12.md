# Part 12 results: ToastHost

- Done: `NToastHost`, the Swift twin of the web `ToastHost`, written but **not compiled**: no Swift job runs before
  part 58 (D13). It takes the whole room, like the web's `position: fixed` column, and places one `NNotification` per
  toast in the bottom right corner, newest at the bottom. Same props as the web: `items`, `ondismiss`, `onaction`,
  `onhold`. Also its story, four parity scenarios, `ToastHostTests` (6 tests) and the harness case. A web adapter,
  `ui/web/src/native/adapters/ToastHost.svelte`, puts the fixed toasts in the scenario's frame, not the window's
  corner (`contain: layout`).
- Left: compile, tests, match and speed, all in part 58.
- Decisions:
  - The Overlays group has its own harness file and story file, since `FeedbackNode.swift` is near the line limit and
    the next overlay parts need them.
  - `Stories.all` joins its groups with `flatMap` instead of a chain of `+`, which gets slow to type-check as groups
    are added.
  - `NToastItem.timeout` returns a `Duration`; the web's `toastTimeout` returns milliseconds. The kinds' icons, tones
    and names were already on `NNotificationKind` (part 3).
- Files (under `ui/swift`): `Sources/NibtreeUI/Components/NToastHost.swift`,
  `Sources/NibtreeUI/Layout/NToastHostLook.swift` (places and layout), `Sources/NibtreeUI/Logic/NToastItem.swift`,
  `Sources/NibtreeShowcase/Parity/Groups/OverlaysNode.swift`, `Sources/NibtreeShowcase/Parity/ScenarioView.swift`,
  `Sources/NibtreeShowcase/StoriesOverlays.swift`, `Sources/NibtreeShowcase/Stories.swift`, `parity/ToastHost.json`,
  `Tests/NibtreeUITests/ToastHostTests.swift`.
- Open questions:
  - The web's toast store (`toasts.svelte.ts`: timers, hold, run the link) has no Swift twin, as this part ports
    `toastModel` only. The story keeps its own list, without timers. The native app will need a store.
  - VoiceOver does not announce a new toast; the web's `alert` and `status` roles do.
  - No scenario is narrower than a balloon with its insets: the web's `max-width` uses `100vw`, the browser window's
    width in the harness, so the two would differ there. A test covers the width rule only.
- For part 58, look first at:
  - The web pictures of `toast-host-*`: the toasts must be in the frame's corner. If they are missing, `contain:
    layout` did not hold the fixed column, and the adapter needs a `transform` instead.
  - Speed of `toast-host-empty`, where the web draws two empty boxes.
  - By hand in the story: the close button shows under the pointer and closes that toast, and "Show again" can be
    clicked through the host.
- PR: #224 (draft, into `feat/GM-146-swift-ui-library`).
