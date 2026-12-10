# Primer

Capture what you hear at work and learn it from the basics up.

![A subject in Primer, on its Understand tier](docs/subject.png)

Someone in a meeting says "webhook". Press a key, type it, carry on. An AI model turns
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

## Choose an AI model

Pick one in Settings, under AI model, or from the command line:

| Provider | What you need | Finds resources by |
|---|---|---|
| **Claude API key** (default) | A key from console.anthropic.com | Web search |
| **Claude plan, via Claude Code** | [Claude Code](https://claude.com/claude-code) installed and signed in to your Pro or Max plan | Web search |
| **OpenAI-compatible or local** | A server address and model: Ollama, LM Studio, llama.cpp, vLLM, OpenAI, Gemini, OpenRouter, Groq… | Suggesting well-known links |

```sh
primer ai use anthropic                  # then: primer key set
primer ai use claude-code --model sonnet # blank model: Claude Code's default
primer ai use openai --url http://localhost:11434/v1 --model qwen3:14b
primer ai test                           # send a tiny request to check it works
primer ai models                         # list an OpenAI-compatible server's models
```

**Claude API key:** create a key just for Primer, ideally in its own workspace
with a monthly spend limit, then paste it in Settings or run `primer key set`.

**Claude Code:** Primer runs your installed `claude` command, so requests use
your plan and count toward its usage limits. Primer never sees your sign-in. It
allows Claude Code no tools except web search, so it can't change anything on
your computer.

**OpenAI-compatible:** hosted servers need a key (`primer key set` after
choosing the server); local ones don't. Models without web search suggest
links from memory, and Primer checks every link and drops broken ones.
Subjects are long, structured replies, so local models of about 14B or more
work best. In Ollama, raise the context length (`OLLAMA_CONTEXT_LENGTH=32768`)
or replies get cut off.

Keys go into the system keychain under service `primer`: the Secret Service
keyring on Linux, Credential Manager on Windows, Keychain on macOS. Primer
reads them from there only: never from `ANTHROPIC_API_KEY` or another tool's
settings.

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

Flag a capture or subject as sensitive and nothing from it is sent to the AI model.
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
primer ai [status | use <provider> … | test | models]
primer key <set|remove|status>
primer remind [--force]
```

## Data

Everything lives in `primer.db` in your user data folder:
`~/.local/share/primer` on Linux, `%LOCALAPPDATA%\primer` on Windows,
`~/Library/Application Support/primer` on macOS (or `$PRIMER_HOME`). Only
non-sensitive terms, their context and your written test answers are sent, and
only to the AI provider you chose. With a local model they never leave your
computer (Primer still checks suggested links over the internet).

## Development

```sh
bin/build && build/primer
bin/test             # builds, then runs the tests with ctest
```

## Credits

Icons are from [Font Awesome Free](https://fontawesome.com), bundled under its
own licence: see `src/fonts/FONT-AWESOME-LICENSE.txt`.
