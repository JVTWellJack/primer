# Primer

Capture what you hear at work and learn it from the basics up.

![A subject in Primer, on its Understand tier](docs/subject.png)

Someone in a meeting says "webhook". Press a key, type it, carry on. Claude turns
it into a subject with five tiers, each with study notes, checked videos and
docs, and a test. Pass a tier's test (80%) to move up.

| Tier | The question it answers |
|---|---|
| 1 Aware | What is it, and why does it matter? |
| 2 Understand | How does it actually work? |
| 3 Apply | Can I do it myself? (a hands-on lab on this laptop) |
| 4 Evaluate | How would I judge whether it's done well and securely? |
| 5 Advise | Could I explain it to a stakeholder and write a finding? |

Also: spaced-repetition flashcards (FSRS, as in Anki), a 25-minute focus timer
with a 60-minute daily goal, a morning reminder, and a permanent learning record
you can export to PDF or CSV for RPL or CPD.

## Requirements

Linux with Qt 6 (`qt6-base`, `qt6-declarative`, `qt6-wayland`), `libsecret`
(for `secret-tool`), `libnotify` and Font Awesome. The installer builds an Arch
package with `makepkg`; on other distros, build with `bin/build` and copy
`build/primer` onto your `PATH`. You also need an Anthropic API key.

## Install

```sh
bin/install          # builds and installs the package; Primer appears in the launcher
```

## Set up the API key

Create a key just for Primer at console.anthropic.com, ideally in its own
workspace with a monthly spend limit. Then either paste it in Settings, or:

```sh
primer key set       # paste the key, press Enter
```

The key goes into your desktop keyring under service `primer`. Primer reads it
from there only: never from `ANTHROPIC_API_KEY` or another tool's settings, so
it is used by Primer and nothing else.

## Capture from anywhere

`primer capture` with no text opens a small capture window. Bind it to a key in
`~/.config/hypr/bindings.lua`, for example:

```lua
-- Primer: capture a term to learn from anywhere.
o.bind("SUPER + ALT + P", "Primer capture", "primer capture")
```

Or from a terminal: `primer capture "SAML" --context "SSO rollout call"`.
Captures are built the next time Primer's window is open.

## Morning reminder

```sh
systemctl --user enable --now primer-remind.timer
```

The hour is set in Settings (or turned off there).

## Sensitive topics

Flag a capture or subject as sensitive and nothing from it is sent to Claude.
Sensitive captures become blank subjects you write up yourself, and written
test answers on a sensitive subject are marked by you against the model answer.

## Keyboard

| Key | Action |
|---|---|
| C | Capture a term |
| Space | Start or pause the focus timer (on Review: show the answer) |
| Ctrl+1 … Ctrl+5 | Today, Inbox, Subjects, Review, Learning record |
| ← / → | Previous or next tier |
| T | Take the tier test |
| 1 2 3 4 | Rate a flashcard: Again, Hard, Good, Easy |
| / | Filter subjects |
| Ctrl+, | Settings |
| ? | All shortcuts |
| Q | Quit |

## Command line

```
primer capture [text] [--context <text>] [--sensitive]
primer inbox | subjects | today [--json]
primer export <csv|pdf> <file>
primer key <set|remove|status>
primer remind [--force]
```

## Data

Everything lives in `~/.local/share/primer/primer.db` (or `$PRIMER_HOME`). Only
non-sensitive terms, their context and your written test answers are sent to
the Claude API, over TLS to api.anthropic.com.

## Development

```sh
bin/build && build/primer
bin/test
```
