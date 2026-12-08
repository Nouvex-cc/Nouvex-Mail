# Design

Nouvex should feel like a tool you're glad to open because it works, not because it tells you how great it is. Calm and minimal, fast, a little warm. The good moments come from things working better than expected.

## Principles

**Content first.** Mail is the interface. Chrome stays quiet: no hero areas, no marketing copy, no onboarding banners inside the product.

**Only show what changes a decision.** No eyebrow labels over headings, no totals nobody asked for ("1,284 messages"), no "last synced 3 min ago" unless sync is actually broken. Inbox gets an unread dot, not a number.

**Fast beats pretty.** Every action has a keyboard shortcut. Nothing waits for an animation. Optimistic updates by default, the network catches up.

**Native where it matters.** Apple apps use SwiftUI, SF Pro and SF Symbols. The web uses our own library. What's shared: palette, tone of voice, spacing logic, shortcuts, and the Mail layout below (rows, conversations, composer). The frame around them is Apple's own: toolbar, search, menus and popovers, and Liquid Glass for what floats over mail, like the reply bar. On the Mac the window itself is the glass, like the web's frame: folders sit on it on the left, and the mail lies in it as a paper panel with a small gap to the window's edge, its corners following the window's own. The window has no title bar or toolbar: search and actions are in a bar at the top of the panel, on glass like a toolbar's groups. On a phone, rows take three lines, swipe left to archive and right to snooze, and writing opens as a glass card that grows out of what started it (the reply bar, Forward, New message), a little in from the screen's edges; the keyboard only lifts its lower edge, so it never turns into a plain sheet. Its folders are a plain page like a home screen: the account switch on the left of the toolbar and the profile on the right, rows without fills or lines, Inbox, Starred and Snoozed first, the rest under a quiet "Mailboxes" header, and writing bottom right. Its colors are generated from the tokens (`bun apps/apple/tokens.ts`).

**Delight is made by people.** Easter eggs, playful transitions and the "wait, that works here?" moments are designed by the team and get as many iterations as they need. They are never generated, never filler, and never get in the way of a fast workflow.

## Palette

Warm neutrals, never pure black or white. The accent is ink, same as the logo, unless the user picks a theme in Settings: then one hue marks what's on, chosen or new (`accent`, `accent-soft`, `accent-text`), the frame around the content can take on a breath of it (Tinted) or be it (Frame), and people can keep a color in their avatar. Themes only set tokens (`data-tone` and `--hue` on the root), so components never know which one is active. The inbox list can sit on a picture the user chooses, blurred, with grain and as faint as they like; conversations are always read on plain paper. Contrast is never left to the theme: every text meets WCAG AA (4.5:1, large text 3:1). A dark frame switches to the dark tokens (`color-scheme: dark`), so its text follows by itself, and its greys keep a fixed distance from its own lightness. Text on the accent turns white or ink with the accent's lightness. A picture is measured when it loads: the panel over it takes dark or light text, whichever lets more of it through, its greys step closer to ink, and the picture shows only as strongly as the secondary text can stand; Settings says when it held a picture back.

| Token | Use |
|---|---|
| `paper` | app background |
| `sunken` | sidebar, wells |
| `raised` | popovers, menus, dialogs |
| `ink` | text, primary buttons, focus ring, unread dot |
| `muted` | secondary text |
| `faint` | placeholders, disabled |
| `line` / `line-strong` | dividers / input borders |
| `hover` / `selected` | row and item states |
| `danger` | destructive actions, errors |
| `scrim` | dimmed backdrop behind dialogs |
| `hold` | fill of a hold-to-confirm button |
| `positive` | confirmed actions (button success state) |

Mail labels get one of six muted hues (`--label-gray`, `red`, `orange`, `green`, `blue`, `purple`) as a tag: a tag-shaped icon in the sidebar, a tinted chip with darker text in front of the subject. An account can take one of the same hues: its avatar in the account picker and, where several accounts mix (All inboxes, a group, search, Starred), the sender's name in its rows, as dark as a chip's text. That's the only color beyond the palette above, and it carries information.

Raw Tailwind colors don't exist in this project (the default palette is removed), so `bg-blue-500` won't compile into anything.

## Type

Schibsted Grotesk on the web, SF Pro on Apple. Base size is 14px, the app is dense but not cramped.

| Token | Size | Use |
|---|---|---|
| `text-xs` | 12 | timestamps, shortcuts |
| `text-sm` | 13 | snippets, secondary UI |
| `text-base` | 14 | default |
| `text-lg` | 16 | message body |
| `text-xl` | 18 | message subject |
| `text-2xl` | 22 | page titles (settings) |
| `text-3xl` | 28 | rare, empty states |

Weights: 400 body, 500 UI labels, 600 emphasis and unread. No light weights, no all-caps labels.

## Shape and depth

Radius `sm` 6, `md` 8, `lg` 12, `xl` 20. Inputs and buttons use `md`, popups `lg`. Cards about a person (the sender card) are softer: `xl` with filled pill buttons, no outlines. Borders separate, shadows only lift things that float (`shadow-pop`, `shadow-dialog`). Never both a heavy border and a shadow on the same element.

## Motion

120 to 200 ms, ease-out, enter slightly faster than exit. Popups fade and scale from 98%, dialogs from 96%. Nothing animates on page load. `prefers-reduced-motion` turns everything into instant changes.

Loading buttons darken and a short segment of their outline runs around them (`<Button loading>`). The segment grows in over about 450 ms and shrinks out in about 150 ms. The button stays where it is, keeps its label and ignores further clicks. With reduced motion the full outline shows instead. Spinners are for things that aren't buttons.

In lists (menus, selects, comboboxes, the command palette) one highlight slides to the focused item instead of items lighting up one by one. Chips (recipients) scale in when added and fade out in place when removed, quick enough never to be waited on; the rest glides. Rows that join a list fade in where they land while the others glide to their new place, only on screen, so hundreds at once stay smooth. Mail that just came in also glows briefly in `accent-soft`; switching accounts or folders doesn't. The first fill is instant.

A select opens over its trigger: the chosen row lands exactly on the trigger's tile, the list unfolds up and down out of it, and picking another row folds the list back while that row glides onto the trigger. Rows run edge to edge, so the row on the trigger is the trigger's size. The account picker and the calendar's month and year use the same select. Where there's no room (or on touch) the list drops below and fades in.

Sliders have an upright rounded bar instead of a round knob; it grows a little while hovered or dragged. Clicking further along the track glides it there (120 ms); dragging follows the pointer directly.

Controls give slightly under the finger: buttons, toggles, checkboxes and radios press in a little (not a trigger that opens a list over itself, the list would land off by the press), a switch's thumb stretches once while it travels. A checkbox's check strokes itself in, a radio's dot grows from the center. Single-choice toggle groups slide one pill to the active option, like lists. Toasts form a deck at the bottom: the newest in front, older ones as slightly smaller cards peeking out behind with their text hidden. Hovering or focusing fans the deck out; new toasts rise from below, dismissed ones drop away or follow a swipe to the side, and the timer pauses while the pointer is on them. On an iPhone the newest toast is one glass pill instead, coming down from the top to a little below the toolbar and going back up when it leaves. A toast can change in place, like "Sending…" with a spinner turning into "Sent" with a green check; a confirmation leaves after two seconds. Fields get the focus ring with a small gap around them, so it never sits on the border, avatars fade in once their image has loaded.

Calendars page with a short fade-through: the old month fades out almost in place, the new one fades in from the paging direction once the old one is gone, so dates never overlap. The month name crossfades while the year stays put. Month and year each open a list around themselves (all months, three years either side) and also take typing: the middle row turns into the field showing what you type and the best match is highlighted; Enter takes it or a typed value outside the list (a year like 1850, a month number). Today has a dot, the week starts on the user's regional first day, and picking a date closes the picker.

Ranges are picked by clicking start and end, or by pressing a day and dragging across the others, the way you select several photos at once. The band between start and end rounds off at each week's edge.

Date fields are typed first; the button on their right opens the calendar. They take almost any way of writing a date (15.10.2026, 10/15/26, 20261015, Oct 15, 15. Oktober, tomorrow, in 2 weeks, friday) and rewrite it in the user's own format. Something that isn't a date stays visible and turns red; Escape restores.

Text fields draw their own caret: it glides to the next character (90 ms) instead of jumping, stays solid while typing and only blinks once you pause. Email and number fields keep the native caret because browsers don't report its position there.

When an action needs confirming, the button turns green for about 1.5 s and its label morphs into the past tense with a check in front (`<Button success="Saved">`): letters both words share stay and glide, the rest fades. The button keeps its size, so nothing around it moves: pass every label it can show (`labels={["Undo", "Sent"]}`) and it sizes to the widest. Leaving letters travel with their neighbours and slide out through the button's edge. `TextMorph` does the same for any text that changes in place.

Actions that can be taken back right after (sending) give a short undo window on the button itself: the label morphs to "Undo" and the outline drains for the length of the window (`<Button countdown={5000}>`). Clicking again cancels. When the outline is empty the action happens and the button confirms as above.

Destructive actions that can't be undone are held, not clicked (`<Button hold={1200}>`): the button fills from the left while held, runs back when let go early, and only acts when full. Space and Enter can be held too. Toasts are for things that can be undone or happened elsewhere.

## Mail

- **Rows** show sender, subject and snippet on one line, the date on the right (time today, weekday this week, date before). Unread is a dot plus semibold, nothing louder. On hover the date crossfades into archive, snooze and delete; on touch a row swipes (left archive, right snooze). Resting on the sender's name brings up a card with their name and address (copy it) and, where the app has them, Write and All messages.
- **Stacks** bundle what one sender started in a short time: in the inbox (not in folders or search), conversations from the same address that keep coming within 3 hours of the one before, over at most 7 hours, take one row at the newest one's place. Starred ones stay out, and every client stacks the same (`@nouvex/sdk/stacks`, its fixture also checks the Apple port). A stack looks like a deck: the row framed by a hairline, the cards behind it peeking out below, each a little narrower; it names the newest subject and what else is in it, and how many. Opening it lists its conversations right under it. On the web and the Mac they are uncovered from the top exactly as far as the rows below glide away, and the stack keeps only its sender; on the iPhone it's the list's own outline with its chevron, each conversation keeping its swipes. Archive, snooze and delete on the stack take all of it.
- **Selection** works like a file list. A row's whole left edge (not just its checkbox) toggles it, and dragging from there gives every row passed the same state, so starting on a selected row deselects. Shift selects a range from the last row, ⌘/Ctrl-click toggles one, X the focused row, ⌘A all, Escape clears. Neighbouring selected rows share one background that grows and shrinks with the run. A bar with bulk actions rises from the bottom.
- **Snooze** offers a few times that make sense right now and a field that understands "tomorrow 3pm".
- **Threads** sit under one slim bar with back, subject and actions, so the mail starts right below it and gets the full width. The newest message is open; the ones before it fold into one row ("3 earlier messages") unless one is unread. Opening one grows it in a single motion while the body fades in from under the snippet it replaces; closing runs the same way back. Quoted history hides behind "•••". Replies go out from a bar floating at the bottom: "Reply to Lena…" with Reply all and Forward next to it (R, A, F).
- **Rich mail** (docs/rich-mail.md) brings its own design and takes the whole reading area when it stands alone. Our frame stays quiet: one slim bar with back, sender, Show classic and the usual actions. Its forms ask before anything is sent.
- **HTML mail** renders sanitized in a sandboxed frame without scripts. In the dark theme it is dark too, recolored element by element (`packages/ui/src/mail-dark.ts`): the mail's paper and its large dark areas become exactly the surface the mail sits on, so it has no edge against the app; panels stay a step lighter, tints and colored buttons keep their hue, text is held to 4.5:1, a dark logo on transparency flips and a drawing on white loses its box. "Show original" brings back its own colors (on Apple a moon in the conversation's toolbar, filled while mail is turned dark). Remote images stay hidden behind a quiet notice until allowed, and then load through the image proxy.
- **The composer** reveals Cc and Bcc on demand (on Apple, Cc, Bcc and From fold into one line under To, like Mail: a tap opens them, and they fold again once they're left empty), takes files dropped anywhere on it (and on a phone a photo straight from the camera), formats with a bar that opens to the left of a round button in the card's corner, right over the keyboard (bold, italic, underline, strikethrough, heading, lists, link; formatted writing goes out as HTML, plain writing as plain text), sends with an undo window and schedules with the snooze picker. Scheduled mail waits under "Scheduled" (next to Snoozed, with when the next one goes, only while there is one), each marked with when it goes out; opening one takes it off the schedule to change it, and closing puts it back on. A new message opens as a window in the bottom right that leaves the inbox usable and folds down to its title. A reply grows out of the reply bar in its place, starts in the text, keeps recipients and subject on one line until clicked and shows what it answers above the text as a card (who, when, two lines; a tap opens the whole history, one message at a time), while it still goes out quoted below. Esc or closing keeps it as a draft.
- **Frame** (`AppShell`): logo, sidebar and header are one sunken surface without a dividing line; the content sits in it as a paper panel with rounded top corners (`xl`) and a small gap to the window's right edge. The panel has no native scrollbar: a thin line in that gap shows where you are, never over the content. It brightens while scrolling and widens under the pointer to be dragged. While a mailbox in view syncs for longer than a moment, a short ink segment runs around the panel's edge, like a loading button. The logo takes the top left, the sidebar (account picker first) starts below it, and search sits centered in the window.
- **One inbox.** Everything comes into one list, like Apple Mail. Chips over it (All, People, Updates, Newsletters, Promotions, Social) filter it; a chip shows only when there's mail for it and has an unread dot, never a number. In the Apple apps the tabs sit in one filter menu instead (next to Select on a phone, in the toolbar on the Mac), with Unread, Starred and With attachments, and the picked tab is the title. Separate categories is a setting: then Promotions, Social, Updates and Newsletters sit under Inbox in the sidebar without icons and open like folders. Search ignores both.
- **Sorting is said once.** "Always sort as" and "Report spam" in a conversation's menu hold for the sender's mail from then on, old and new, with Undo in the toast. Nobody keeps folders tidy by hand. Spam shows under Junk wherever it is on the server.
- **Codes and meetings** wait in cards at the bottom of the sidebar, right above the profile, and only while they're useful: a sign-in code for 5 minutes after it arrives (Copy), a meeting from 15 minutes before it starts until it ends (Join, only for Zoom, Meet, Teams and Webex links). Both times are in Settings. At most three cards, the most urgent at the bottom; clicking one opens its mail. The engine finds them, so every client shows the same.
- **Groups** read several accounts as one inbox, and an account can be in several. The account picker lists All inboxes, the groups, then the accounts, in the order set in Settings, and the keys 1 to 9 (⌘1 to ⌘9 in the Apple apps) pick them. A group can have focus times: outside them it rests, its mail waits out of All inboxes without unread dots, and the group itself says until when. A muted account or group keeps its mail in All inboxes without an unread dot. A new message goes out from the account last used with its first recipient until another one is picked.
- **Archived accounts** are for addresses you rarely use. They leave All inboxes and the account picker and wait behind an "Archived" row at its end, like archived chats; picking one opens it and checks it for mail, and it goes back behind "Archived" once you switch away. Answers to mail you sent from one still show in All inboxes (a setting), and search finds the rest with "In archived accounts". They have no open connection, the engine checks them once a day.
- **Signing in** on Apple starts on a still landing: the logo, one line on what Nouvex is, and the app on a drawn phone over three soft, blurred label hues, the only place they're used as decoration. A glass panel on the bottom edge holds the ways in (Sign in, a passkey, Use your own server). Sign in turns the same panel into the form, our server set and its host shown under the title, a tap away from changing; each step (the two-factor code) swaps the content and the panel takes its new size in one motion, never taller than it needs.
- **Settings** live in the same frame: the sidebar lists the groups (accounts, one page each, then the app), the header search finds any setting across pages and lands on it with a short highlight, and every setting has a link (`/settings/appearance#mode`). `mod+,` opens it. Choices about how mail behaves follow the user to every device; the look stays with the device. A row is a label with a short hint on the left and its control on the right, or below them when the control is wide. Parts of the app add their own group in `apps/web/src/settings/registry.ts`.
- **Navigation:** one sliding highlight marks the current folder; label tags are the only extra color; the account picker is a select (see above) showing the current account; search reads like you'd say it ("lena", "from jonas", "since friday", "unread" offer filters that become readable chips; typed operators like `from:` still work), rests as a borderless pill and opens into a card with the suggestions; `?` lists every shortcut.

## Icons

MingCute (line style) on the web, SF Symbols on Apple, 16px, stroke 1.75. Import them from `@nouvex/ui/icons`; to add one, put it in `packages/ui/scripts/icons.ts` and run `bun run --cwd packages/ui icons`, which writes plain components (no icon font, nothing fetched at runtime). An icon sits next to a word or replaces one in a toolbar with a tooltip. Never decorate with icons.

## Don't

- Icons in tinted squares or circles
- Cards with a colored stripe on one side
- Gradient text, glass effects, glow
- Emoji in UI copy
- Counters and stats as decoration
- Exclamation marks, "Welcome back!", "Oops!"
- Skeleton screens for things that load in under 300 ms
- Restyling library components from the outside, add a variant instead

## Copy

Sentence case. Buttons say what happens ("Archive", "Send later"), toasts confirm it ("Archived", with Undo). Errors say what went wrong and what to do next, no apologies.

## Code

Components live in `packages/ui` (Apache-2.0) on top of Base UI. Tokens live in `packages/ui/src/styles.css`. Apps import both and never define their own colors, radii or shadows. `bun run lint` enforces this through `@shadcn/lint`.
