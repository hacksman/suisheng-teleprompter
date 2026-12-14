# SuiSheng Cue (随声提词)

[简体中文](README.md) | English

A macOS teleprompter that scrolls as you speak. Your Mandarin speech is recognized on your Mac, and nothing is uploaded or recorded.

![SuiSheng Cue: the words you've read turn green, and the script waits when you pause](docs/screenshot.png)

Fixed-speed teleprompters never quite match your pace. Pause to think and the script keeps scrolling; speed up and you end up waiting for it. SuiSheng Cue follows wherever you are in the script. When you pause, it waits. If you stumble, click the line and carry on from there.

SuiSheng Cue is made for Mandarin scripts. The interface is in Chinese, and voice following uses macOS's Mandarin dictation.

## Features

- **Voice following**: macOS's built-in Mandarin dictation transcribes you as you talk, and the result is aligned with the script character by character. It keeps up when you add words, rephrase, or reread a sentence, and it never moves on while you pause.
- **Fixed-speed scrolling**: if you'd rather keep the microphone off, switch to scrolling at a set number of characters per minute.
- **Always on top**: the window floats above other apps, including full-screen ones, so you can place it right below your camera. Press ⌘K for a compact window.
- **Easy-to-read lines**: lines break at punctuation and natural pauses, the current line is highlighted, and the characters you've read turn green. Your display stays awake while it's playing.
- **Script extraction**: in Markdown files, it reads only the section whose heading contains 提词器 ("teleprompter"), skipping shooting notes, remarks, and tables. Cue numbers and timestamps are removed from SRT and VTT subtitles.
- **Send scripts from AI**: an included agent skill lets Codex, Claude Code, or another AI tool that can run local commands put a script straight into the window when you ask.
- **Privacy**: audio is processed in memory and never saved. The microphone turns off when you pause, minimize, hide, or quit.

## Requirements

- A Mac with Apple silicon running macOS 26 or later. Voice following uses the on-device dictation API introduced in macOS 26.
- Mandarin Chinese added as a dictation language in System Settings → Keyboard → Dictation. Without it, you can still use fixed-speed scrolling.
- To build from source: Xcode 26, or Command Line Tools with the macOS 26 SDK.

## Installation

### Download

Download the latest zip from [Releases](https://github.com/hacksman/suisheng-teleprompter/releases), unzip it, and drag 随声提词.app into your Applications folder.

The app is ad-hoc signed and isn't notarized by Apple, so macOS blocks it the first time you open it. When you see the message that the developer can't be verified, go to System Settings → Privacy & Security and click Open Anyway near the bottom. Alternatively, run this in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/随声提词.app
```

### Build from source

```sh
git clone https://github.com/hacksman/suisheng-teleprompter.git
cd suisheng-teleprompter
./build.sh /Applications/随声提词.app
```

Without an argument, the app is written to `build/随声提词.app`. Every rebuild changes the signature, so macOS may ask for microphone access again.

## Recording

1. Open SuiSheng Cue and drag the window just below your camera.
2. Press Space to start. Allow microphone access the first time, and start talking when you see 正在听 ("Listening").
3. Read from the screen. Green characters have been matched; white ones are still ahead.
4. Press Space to pause when you're done.

SuiSheng Cue doesn't record video, so keep using your usual camera or screen recorder. Recording the whole screen captures the teleprompter as well, so when you record your screen, capture only the window you need.

Mandarin recognition sometimes lags by half a beat, and it can lose your place when there are lots of proper nouns or when you skip a long passage. Click the line you're reading, scroll, or press ↑ ↓ to get back in sync, or drag the progress bar at the bottom to jump further.

| Shortcut | Action |
|---|---|
| Space | Start / pause |
| ↑ ↓ | Previous / next line |
| Esc | Pause, or leave the compact window |
| ⌘R | Back to the beginning |
| ⌘K | Toggle the compact window |
| ⌘E | Paste or edit the script |
| ⌘O | Open a script or subtitle file |
| ⌘= / ⌘- | Larger / smaller text |
| ⌃⇧Space | Start / pause from any app (off by default; turn it on in settings) |

Space and the arrow keys work while the teleprompter window is active. Text size, scrolling speed, and background opacity are in the settings at the top right.

## Loading a script

- **Paste**: press ⌘E, paste or edit your script, then click 使用这篇稿 ("Use this script"). It's saved as a local draft, and the original file is left untouched.
- **Open a file**: press ⌘O to open a UTF-8 Markdown, TXT, SRT, or VTT file.
- **Scripts folder**: put your scripts in `~/Documents/口播/选题/` with 口播稿 ("script") in the file name, such as `2026-12-14-新选题-口播稿.md`. Click the title at the top left to switch between them. On launch, the app opens the file whose name sorts last, which is the newest one if you name files by date.
- **Command line**: `open -a /Applications/随声提词.app script.md`. The script won't be replaced while it's playing or being edited.

When a Markdown file has a section whose heading contains 提词器, such as `## 口播稿（提词器版）`, only that section is read, up to the next heading or a paragraph starting with `**备注` (notes) or `**可删` (optional cuts). Blockquotes, tables, images, and horizontal rules are skipped, and links keep only their text. See the [sample script](Examples/第一次用随声提词-口播稿.md) for the format.

## Sending scripts from AI

[`skills/send-to-teleprompter`](skills/send-to-teleprompter) is an agent skill. Copy the whole folder into your AI tool's skills directory:

```sh
cp -R skills/send-to-teleprompter ~/.codex/skills/    # Codex
cp -R skills/send-to-teleprompter ~/.claude/skills/   # Claude Code
```

Then, in an AI chat that can run local commands, say something like:

- 「把刚才这版送到提词器。」("Send the version we just wrote to the teleprompter.")
- 「把最新的字幕导入随声提词。」("Import the latest subtitles into SuiSheng Cue.")

The skill hands the script to the app and reports success only after the app's receipt confirms the title and line count. If the teleprompter is playing or you're editing, it asks you to pause first instead of interrupting your recording.

You can also run the script yourself:

```sh
python3 skills/send-to-teleprompter/scripts/send.py --file script.md
pbpaste | python3 skills/send-to-teleprompter/scripts/send.py --stdin --title "From clipboard"
```

`--latest-srt` picks the newest subtitle file in `~/Documents/口播`, and `--latest-script` picks the newest script in `~/Documents/口播/选题`. If your folder is somewhere else, set the `SUISHENG_HOME` environment variable.

## Privacy

- Voice following uses macOS on-device dictation. Audio is processed in memory only, and it's never uploaded or saved.
- The microphone turns on only after you press start, and turns off when you pause, minimize, hide, or quit.
- Drafts and settings are stored in local preferences. The app itself contains no networking code.

## Development

There's no Xcode project. All sources compile directly with `swiftc`.

| File | Purpose |
|---|---|
| `App.swift` | Launch, window, menus, and shortcuts; receives files opened from other apps |
| `Model.swift` | Playback state, script sources, drafts, and settings |
| `Script.swift` | Script extraction, line breaking, and `Follower`, which aligns recognized speech with the script |
| `Voice.swift` | Microphone input and on-device dictation with macOS 26's `SpeechAnalyzer` |
| `Reader.swift` | Draws the script |
| `Interface.swift` | SwiftUI interface |
| `Shortcut.swift` | Optional global shortcut |
| `Tools/Icon.swift` | Generates the app icon at build time |

Run the tests that don't need a microphone:

```sh
./test.sh
```

Replay a recording at its original speed to check voice following without opening the microphone:

```sh
swiftc Script.swift Voice.swift Tests/Stream.swift -o /tmp/suisheng-replay
/tmp/suisheng-replay script.md recording.wav
```

The UI test opens a window and simulates clicks. Screenshots are saved to `SNAPSHOT_DIR`, which defaults to the temporary directory:

```sh
swiftc -D TEST_UI ./*.swift Tests/UI.swift -o /tmp/suisheng-ui
/tmp/suisheng-ui
```

The send script passes the file to the app with `open -a`. When the app receives a file from a temporary folder whose name starts with `suisheng-`, it writes the result to `cueReceipt` in its preferences, and the script checks it to confirm the import.

## License

[MIT](LICENSE)
