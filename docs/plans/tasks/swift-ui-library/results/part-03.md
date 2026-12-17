# Part 3 results: Notification

- Done: `NNotification` written (not yet checked by CI): one canvas draws the balloon's shadow, panel and border (or
  the row's hover light), the kind's icon, the title, the unread dot, the source, the time and a detail that fits;
  `NLink` for the action, `NIconButton` for close (made only while the pointer is over it, its room always kept)
  and a scroll view for a detail that may be taller than the token are the only other views. Story, four parity
  scenarios, `NotificationTests` (8 tests), the harness case and the web adapter (`closable` stands for
  `ondismiss`). Coverage no longer lists Notification (82 of 137, 55 left).
- Left: CI on the PR (match and speed), fixes if it fails.
- Decisions: none beyond the Code section.
- Files: `ui/swift/Sources/NibtreeUI/Components/NNotification.swift`,
  `ui/swift/Sources/NibtreeUI/Layout/NNotificationLook.swift`, `ui/swift/Sources/NibtreeUI/Layout/NNotificationPaint.swift`,
  `ui/swift/Sources/NibtreeShowcase/Parity/Groups/FeedbackNode.swift` (the case),
  `ui/swift/Sources/NibtreeShowcase/Parity/Groups/FeedbackNotification.swift` (its props struct: FeedbackNode.swift
  is at the 300-line limit), `ui/swift/Sources/NibtreeShowcase/StoriesFeedback.swift`,
  `ui/swift/parity/Notification.json`, `ui/swift/Tests/NibtreeUITests/NotificationTests.swift`,
  `ui/web/src/native/adapters/Notification.svelte`, `docs/wiki/developer/Swift-UI-Library.md`.
- Open questions: the web title and detail are selectable (`user-select: text`); the Swift twin draws them in a
  canvas, so they cannot be selected yet. Selecting would need a SwiftUI text view, which costs the match and the
  speed. Also left out: the icon's tooltip (the kind's name) and `onhold` on keyboard focus.
- PR: not opened yet.
- CI: not run yet.
- Base: `ci-baseline.md` did not exist on `origin/feat/GM-146-swift-ui-library` at 5d24a59a when this part started
  (part 1 runs at the same time), so no known failures were read from it.
