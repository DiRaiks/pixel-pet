# Privacy and security

## Report a vulnerability

Please [report a vulnerability privately through GitHub Security Advisories](https://github.com/DiRaiks/pixel-pet/security/advisories/new). Include the Pixel Pet and macOS versions, the affected feature and steps to reproduce with synthetic data. Remove project paths, session IDs, prompts, commands, tokens and personal details from logs or screenshots.

## Local data

- **Agent status.** Claude Code hooks send events over `~/.pixelpet/pet.sock`. While a request is pending or a turn is quiet, the pet can read the end of the session transcript to recognize an answer or interruption. Codex activity comes from `~/.codex/sessions` while **Show Codex sessions** is enabled.
- **Returning to a session.** The pet checks the host app and counts windows by owner and layer. It does not store window titles or capture screen contents. When the target is ambiguous, you can copy a path or session ID yourself.
- **Settings and history.** Settings, display position and cached limits live in `~/.pixelpet/config.json`. The optional weekly recap stores daily totals per project. The opt-in event log can include short session IDs, project names, event types, tool and model names, context and usage percentages. The weekly statistics and event log exclude prompt text or tool arguments.
- **Quick questions.** The Claude CLI can write session transcripts including the contents of submitted files. See [files and cleanup](README.md#what-it-changes-on-your-mac) for locations and retention.
- **Calls and dictation.** Meeting reminders read calendars with your permission. Dictation uses the microphone while listening and recognizes speech on the Mac. Dictating in an open question card can submit a follow-up to Claude when you finish.
- **YubiKey.** The touch hint watches for a specific smart-card service message in the macOS system log.
- **Desktop reactions.** The optional [Mac](README.md#reacting-to-the-mac) and [activity](README.md#noticing-what-you-do) reactions use system signals such as device state, the foreground app and time since the last key press. The pet does not record keystrokes.

## Selection and clipboard

Pressing ⌃⌥T asks the foreground app for selected text through Accessibility. On macOS 27.3 and later, Pixel Pet checks access for that app. A denial stops automatic reading. Detected secure fields and secure input stop the operation and hide the paste button.

When access is allowed but the app cannot provide a selection, Pixel Pet may simulate ⌘C. It first checks event access and saves a copy of the clipboard. If it cannot safely snapshot the clipboard, it skips the shortcut. It restores the snapshot after detecting a copy while the source stays active. Switching apps or a copy arriving after the timeout can leave the new clipboard contents in place.

**Paste and translate** reads the current clipboard text when you click it. Apple Translation processes the text locally. **Translate with Claude** sends the original text to Claude.

## Network access

- The Claude CLI handles questions, submitted attachments and optional Claude translations. Refreshing Claude limits also uses a short Haiku request and consumes quota. Automatic Claude probes are opt-in under **Settings → Agents → Refresh Claude limits**.
- When Codex monitoring is enabled, Pixel Pet can ask the native `codex app-server` for account limits. This check makes no model request.
- Stable downloads check the [GitHub release feed](https://github.com/DiRaiks/pixel-pet/releases/latest/download/appcast.xml) daily by default. **Settings → General → Check for updates** controls scheduled checks. Manual checks remain available. See [how updates are signed](docs/DEVELOPMENT.md#updates-sparkle).
- macOS may download language models for speech recognition and translation.
