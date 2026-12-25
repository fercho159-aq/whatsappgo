# Desktop application override

This file is the authoritative visual specification for the native desktop
client and overrides the generic product palette in `../MASTER.md`. The layout
follows the conventions of Apple's Messages on macOS: a quiet grey sidebar, a
plain conversation surface, grouped bubbles and a capsule composer. The green is
WhatsAppGo's own, and WhatsApp behaviour (per-message times and receipts,
reactions, quotes) is unchanged. macOS is the platform this is verified on.

## Tokens

| Role | Light | Dark |
| --- | --- | --- |
| Primary / label on primary | `#0E7A42` / `#FFFFFF` | `#30D158` / `#06210F` |
| Primary container / its text | `#D8F0E1` / `#0A3D22` | `#17402A` / `#D6F5E3` |
| Surface, chat canvas, composer | `#FFFFFF` | `#1C1C1E` |
| Navigation rail and sidebar | `#F2F2F7` | `#242426` |
| Raised surface (menus, dialogs) | `#FFFFFF` | `#2C2C2E` |
| Incoming bubble | `#E9E9EB` | `#2C2C2E` |
| Outgoing bubble | `#0E7A42` | `#0E7A42` |
| Primary text / muted text | `#0A0A0A` / `#5F5F64` | `#F2F2F7` / `#A1A1A8` |
| Hover / selected / pressed row | `#E8E8ED` / `#DCDCE1` / `#D1D1D6` | `#2F2F32` / `#3A3A3C` / `#48484A` |
| Border | `#D1D1D6` | `#3A3A3C` |
| Danger | `#C50014` | `#FF8A84` |

Anything drawn on the outgoing bubble uses the `outgoing*` tokens
(`outgoingText`, `outgoingTextMuted`, `outgoingLink`, `outgoingInset`,
`outgoingReadReceipt`), never `text`, `textMuted`, `primary` or `link`. Labels on
a `primary` fill use `primaryText`, which is dark in the dark theme. Muted text on
a selected or pressed row in the dark theme uses `text`.

- Contrast: 4.5:1 for text, 3:1 for icons, marks and focus rings.
- Radii: `radiusSmall` 6 (controls), `radiusMedium` 10 (rows, cards, fields,
  menus), `radiusLarge` 18 (bubbles, dialogs). Capsules use `height / 2`.
- Spacing: a 4 px grid through the `spacing*` tokens (4, 8, 12, 16, 24).
- Type: `fontMeta` 11, `fontSmall` 12, `fontControl` 13, `fontBody` 15,
  `fontTitle` 17, `fontLargeTitle` 22. Emphasis by weight before size.
- Faces: the system font and Apple Color Emoji on macOS, bundled Roboto and Noto
  elsewhere.
- Icons: Lucide line icons through `TintedIcon`, tinted by theme.
- States: every control has distinct hover, pressed, disabled and keyboard-focus
  states. The focus ring is 2 px `primary`. Pointer targets are at least 32 px
  even when the glyph is smaller.
- Shortcut text shows `Theme.commandKey`, so macOS readers see ⌘.

## Conversation

- Bubbles: radius 18 (never more than half the height), no border, 12 px side
  padding. A curved tail at the bottom, on the last bubble of a group only.
- A group is consecutive messages by one writer, on one day, no more than five
  minutes apart, not split by a system message or the unread divider
  (`starts_group`, `ends_group` from `MessageListModel`). 2 px within a group,
  8 px between groups. The writer's name shows on the first bubble only.
- Date separator: centred 12 px muted semibold text, no pill.
- The canvas is plain. There is no wallpaper.
- Composer: attach as a round button outside the capsule, 1 px border, a round
  green send button inside it.

## Measured desktop geometry

| Component | Geometry |
| --- | ---: |
| Navigation rail | `64 px` wide |
| Rail action | `40 × 40 px` |
| Sidebar, conversation, drawer, media, and feature headers | `64 px` high |
| Chat filter strip | `42 px` high |
| Search field | `36 px` high, radius 10 |
| Filter chip | `32 px` high, no border |
| Archived row | `49 px` high |
| Chat row | `72 px` high |
| Chat avatar | approximately `49 × 49 px` |
| General menu row | `36 px` high |
| App menu | `280 px` wide |
| Chat context menu | `238 px` wide |
| Message menu | `196 px` wide |
| Attachment menu | `154 px` wide; eight `35 px` rows |
| Message-options icon | `16 px` glyph in a transparent `32 px` hit target |
| Quick-react control | `26 px` visible circle in a `36 px` hit target |
| Quick-reaction tray | `44 px` high; `32 px` cells |
| Contact drawer | `540 px` wide |
| Contact avatar | `120 × 120 px` |
| Photo/video bubble | `336 px` maximum outer width; also bounded by conversation width |
| Photo/video horizontal image gutter | `4 px`; captions retain the `11 px` text gutter |
| Document bubble | `336 px` maximum outer width; `4 px` horizontal card gutter |
| Document card | Up to `328 px` wide, at least `66 px` high; grows for two-line names; `24 × 28 px` filled type badge; filename `14 px`, details `11 px` |
| Jump to latest | `44 × 44 px` circle, `22 px` down-chevron; `16 px` from the viewport's right edge and `12 px` above its bottom |
| Unread divider | `44 px` slot, centered `24 px` rounded pill, `12 px` semibold label; `8 px` gap before the message |

These values are component baselines, not permission to hard-code unrelated
layouts. Preserve relative density when a platform font or scale factor changes.
Text-message bubbles are content-driven, cap at 68% of the conversation pane and
at 620 px on a wide window. Photo/video bubbles use a separate 336 px outer cap
(approximately 420 device pixels at 125% scaling, matching the supplied Web
reference). The preview uses up to 328 px with 4 px horizontal gutters; captions,
sender labels, and quotes wrap or elide within the same bubble instead of
expanding it beside the image. At narrower widths both preview and caption
shrink together. Bubbles must not resize when an asynchronous thumbnail is
replaced with a higher-quality source. Stickers keep their separate unframed
treatment, and the full-size viewer is not limited by the chat preview cap.

## Responsive behavior

- The direct filter row is **All**, **Unread**, and **Favorites**. **Groups** is
  also direct at `440 px` or wider and moves into the chevron overflow below
  that width.
- Do not append the unread total to the **Unread** chip label.
- The filter strip precedes the **Archived** row.
- Popup menus are laid out to their final visibility-dependent height and then
  clamped to an 8 px window margin. Opening near the composer or a window edge
  must never cut off the final action.
- Keep `40 px` rail actions and larger invisible pointer targets where needed;
  the visible message-hover chrome remains compact and transparent.

## Interaction rules

- Group header activity names the members typing or recording, with independent
  expiry and stop handling. Keep the existing 12 px muted status line, render
  names as plain text with RTL isolation, and middle-elide long status text
  without growing the header. Expose the full status through a hover/focus
  tooltip and the header's accessible description. Direct-chat labels stay
  unchanged; idle groups do not show online/last-seen information.

- New community in New chat and the Communities header share one creator.
  Keep a visible name label, Unicode character counter, inline failure recovery
  and a fixed Create/Cancel footer. Escape returns focus to the launching page;
  closing or switching accounts must not let a late response change navigation.
  Show only implemented fields and explain remaining setup limitations.

- New chat's New group row and the menu/shortcut open the same two-step creator:
  searchable member selection, then a named Create confirmation. Keep selected
  people and the name when going Back, filter contacts without losing selection,
  retain inline errors on failure, and disable duplicate submissions. Use a
  virtualized member list, bounded search, semantic colors and keyboard focus.

- Keep the moon/sun theme toggle directly below the update action and above
  Media in the navigation rail. Use the same 40 px target and 22 px Lucide
  glyph, a target-mode tooltip, and visible keyboard focus. Toggling preserves
  the current page and draft, saves the appearance choice, and leaves System
  default available in Settings.

- Group name/description edit actions sit next to the copy actions: 14 px
  Lucide pencils inside 32 px keyboard-focusable targets, shown only when live
  permissions allow editing. Editors use the existing semantic colors and
  confirmation buttons. Keep description scrolling inside the modal so Save
  remains visible. Errors retain the draft; Escape restores group-info focus.

- Group permissions use an overview followed by a single-field editor with
  explicit Save/Cancel. Keep unknown values distinct from Off and let members
  read values without enabling admin actions. Radio choices retain native
  keyboard behavior but render with semantic colors in every desktop style.
  Escape cancels an unsaved field back to the overview, then restores focus to
  the entry row. Pending saves explain that closing does not cancel submission;
  late replies must never reopen the dialog or change its account/chat target.

- Pending join requests use an admin-only, bounded 560 × 600 px dialog with a
  searchable, virtualized list and plain-text identity labels. Review one person
  at a time: an explicit confirmation names the applicant and action, with Cancel
  focused initially and a danger-colored Reject control. Keep loading, empty,
  offline, unavailable timestamps and failed responses distinct. Failures require
  a refreshed list before another decision. Escape steps back to the list and
  then Group info; switching chats/accounts dismisses the dialog. A pending
  submission can be closed but not cancelled, and late replies cannot reopen it.

- Group photo editing uses the system file chooser followed by a bounded
  460 × 560 px preview dialog, a fixed square preview, and explicit Save/Cancel.
  Preserve the original image. Removing a photo is a separate confirmation
  with plain-text group identity, Cancel focused, and semantic danger styling.
  Escape returns from removal to the editor, then restores the entry-row focus
  in Group info. Errors retain the preview but require reopening before another
  submitted change; pending work cannot duplicate or hijack another chat/account.

- Group mention suggestions sit above the composer in a bounded 380 px
  surface, with 56 px member rows, 36 px avatars and 14 px plain-text names.
  Use semantic colors in both themes, elide long names and expose full names
  through tooltips/accessibility. Keep keyboard focus in the composer;
  Up/Down navigates, Enter/Tab selects, Escape dismisses without leaving chat.
  Reposition after window/composer layout changes. Selected tags and received
  names use the primary color and medium weight, never unescaped rich text.

- Let each `ListView` own wheel physics. Preserve the top visible identity and
  pixel offset when rows are inserted or reordered; model refreshes must not
  reset the user's scroll position.
- Follow new messages only while the conversation is already at the latest
  message. Loading older history preserves the visible anchor.
- Show the floating down-chevron away from the latest message. Activation
  cancels pending history navigation, returns to the newest message and
  restores following, without changing the message or composer layout.
- Document cards wrap filenames to two lines with ellipsis and a full-name
  tooltip. The whole card saves to Downloads; it has no separate Open button.
  Use a PDF-red type badge and a muted inset panel, preserving keyboard focus
  and busy feedback without changing card size.
- The unread divider sits below any date pill and above the first unread
  incoming message. Use `Theme.unreadSeparator` and `unreadSeparatorBand`,
  with a complete count label and no focus changes or height animation.
- Menus opened by a hover affordance and by right-click expose the same action
  family and eligibility rules.
- Image media opens in the native viewer at aspect-fit 100%; zoom remains
  centered and Copy/Save are available without cropping the source.
- Playback marks supported audio/video as played and message information shows
  only receipt rows actually supplied by the backend.
- Every icon-only action has an accessible name. Unsupported linked-device
  actions are disabled or explain their limitation instead of failing silently.

The complete measured reference and remaining functional gaps are documented in
`../../../docs/WHATSAPP_WEB_PWA_CONTROL_INVENTORY.md` and
`../../../docs/WHATSAPP_WEB_PWA_GAP_AUDIT.md`.

Search and starred-message results share sender/date/media summaries, visible
loading/error states, and keyboard traversal. Calendar selection uses the user's
weekday order and disables future dates. Selected-media operations show byte
totals and progress, retain selections after partial failures, and never use
the revoke-for-everyone API for local deletion. Video controls expose keyboard
focus and keep volume/rate settings separate from voice-note playback.
