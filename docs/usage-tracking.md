# Usage tracking

Usage is a personal, native macOS menu-bar app.

## App behavior

- Track Codex (OpenAI) and Claude subscription limits side by side, each in its own tab.
- Codex: track the seven-day usage window, the five-hour usage window when returned, and available rate-limit reset
  credits. Read authentication from `~/.codex/auth.json`; never refresh, modify, or store Codex credentials.
- Claude: track the seven-day and five-hour usage windows, and Fable's weekly limit when the account has one. Show
  Fable's weekly limit only in the Claude tab, not in the menu bar. Read authentication from Claude Code's
  `Claude Code-credentials` login Keychain item; never refresh, modify, or store Claude credentials. An expired token
  means Claude Code must run again. Read the item through `/usr/bin/security`, the tool Claude Code writes it with, so
  Claude Code's token refreshes do not bring back a Keychain password prompt.
- Show both providers in the menu bar, each behind its logo, with five-hour and weekly remaining usage and reset times.
  Keep the label compact: stack the five-hour row above the weekly row, and lead each row with a remaining bar and its
  pace marker. Omit AM/PM from the five-hour reset time, since it is at most five hours away.
- Hide a provider from the menu bar while its latest refresh shows no access: a missing, unreadable, rejected, or
  expired login, or no weekly limit, as after a subscription ends. Its tab still shows the reason. Temporary failures,
  such as network errors, rate limiting, or server errors, keep showing the last values. When no provider has access,
  show "Usage" instead so the menu bar item stays clickable.
- An exhausted window hides its remaining percent but keeps its bar and reset time. While the weekly window is
  exhausted, show only the weekly row for that provider. A window is exhausted when its displayed remaining usage
  rounds to 0%.
- Keep the app out of the Dock and do not add ordinary windows.
- Refresh both providers on launch, every five minutes, and on explicit user request. A failure on one provider does not
  block the other, and a failed refresh keeps the last successful values.

## Usage windows

- Codex: identify the weekly and five-hour windows by duration, regardless of API slot. The five-hour window is
  optional.
- Claude: read the weekly window from `seven_day` and the five-hour window from `five_hour`, where `utilization` is the
  used percent. The weekly window is required; a five-hour window without a reset time has not started and is hidden.
- Claude Fable: read the weekly limit from the `limits` row whose `kind` is `weekly_scoped` and whose
  `scope.model.display_name` starts with the word "Fable", where `percent` is the used percent. It is optional, and
  hidden without a reset time.
- Remaining usage is `100 - usedPercent`.
- Treat the server-provided reset and expiration timestamps as authoritative, except for a
  [weekly reset override](#weekly-reset-override).

## Weekly reset override

The user can override the reset of the current week separately for Codex and Claude, in that provider's tab, for when a
week ends sooner than the provider reports.

- The override replaces the weekly reset in the tab, the menu bar, and [pacing](pacing.md). It never changes the
  five-hour window. Claude's override also applies to Fable's weekly limit, since both reset together.
- An override can only shorten the week. Offer times from one hour ahead up to the provider's reset, and no new
  override in the week's last hour.
- While an override is active, show the provider's own reset on the button that removes the override.
- Remember the override across launches.
- The override ends when the provider starts a new week. If its time passes first, the provider's reset applies again.
- Providers report slightly different reset times for the same week, so treat reset times less than an hour apart as the
  same week.

### Known gaps

- With a 12-hour clock, typing a morning hour while the picker shows an afternoon reset day reads the hour as PM. If that
  is past the provider's reset, the picker returns to the previous time. Setting AM first works. The native picker
  applies its limits this way, and a custom control is not worth it.
- An unused Codex week may keep moving its reset forward until Codex is first used. An override set before then ends once
  the reset has moved an hour. Such a week looks the same as a new one, so the two cannot be told apart.

See [pacing](pacing.md) for usage targets, shared by both providers and both windows.
