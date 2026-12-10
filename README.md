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

## Install

Primer is a Qt 6 app. It's developed on Linux; the Windows and macOS builds use
the same code but are less tested.

**Download:** the [Releases page](https://github.com/JVTWellJack/primer/releases)
has an AppImage for any 64-bit Linux (make it executable and run it) and a zip
for 64-bit Windows (unzip it and run `primer.exe`). The Windows build is new,
so please report anything that doesn't work.

**Arch Linux:**

```sh
bin/install          # builds and installs the package; Primer appears in the launcher
```

**From source on other Linux, Windows or macOS:** install Qt 6.4 or later and CMake 3.28 or
later, then:

```sh
cmake -S . -B build
cmake --build build
```

The program is `build/primer` (`build\primer.exe` on Windows). On Linux the
build also needs the `libsecret` development files. If QtKeychain isn't
installed, the build downloads and builds a pinned copy.

## Set up the API key

Create a key just for Primer at console.anthropic.com, ideally in its own
workspace with a monthly spend limit. Then either paste it in Settings, or:

```sh
primer key set       # paste the key, press Enter
```

The key goes into the system keychain under service `primer`: the Secret
Service keyring on Linux, Credential Manager on Windows, Keychain on macOS. Primer reads it
from there only: never from `ANTHROPIC_API_KEY` or another tool's settings, so
it is used by Primer and nothing else.

## Capture from anywhere

`primer capture` with no text opens a small capture window. Bind it to a global
shortcut in your desktop settings. On Hyprland, add it to
`~/.config/hypr/bindings.lua`, for example:

```lua
-- Primer: capture a term to learn from anywhere.
o.bind("SUPER + ALT + P", "Primer capture", "primer capture")
```

Or from a terminal: `primer capture "SAML" --context "SSO rollout call"`.
Captures are built the next time Primer's window is open.

## Morning reminder

Primer sends the reminder while its window is open. On Linux with systemd it
can also send it when Primer is closed:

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

Everything lives in `primer.db` in your user data folder:
`~/.local/share/primer` on Linux, `%LOCALAPPDATA%\primer` on Windows,
`~/Library/Application Support/primer` on macOS (or `$PRIMER_HOME`). Only
non-sensitive terms, their context and your written test answers are sent to
the Claude API, over TLS to api.anthropic.com.

## Development

```sh
bin/build && build/primer
bin/test             # builds, then runs the tests with ctest
```

## Credits

Icons are from [Font Awesome Free](https://fontawesome.com), bundled under its
own licence: see `src/fonts/FONT-AWESOME-LICENSE.txt`.
