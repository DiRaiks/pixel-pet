# Pixel Pet roadmap

Pixel Pet keeps you company while you work. A glance should tell you whether work is moving, someone needs an answer, or you can leave things alone. A card can explain the signal. You can keep answering in the app where the work started.

## Released in 1.0.0

[Download 1.0.0](https://github.com/DiRaiks/pixel-pet/releases/tag/v1.0.0) · [Release history](../CHANGELOG.md) · [How to use Pixel Pet](../README.md#agents)

On the desktop, the pet finishes climbing out of the update box before ringing for a call that still needs a reminder. It checks the number of windows before bringing a session’s app forward. If it cannot read selected text, the translation card offers a manual paste unless it detects secure input.

## Proposed next steps

The version numbers below suggest an order for the work. Scope depends on what the review finds.

### 1.1 · Can you trust the status?

Start with a replay. One Claude Code session asks for permission, a second session finishes, and the user answers in the original app. Check the visible signal, the session list and the click target at each step. The waiting session should stay visible until the answer arrives. Once work resumes, the pet should clear that signal without a click.

| Scenario | What to check |
| --- | --- |
| Interrupted or quiet work | Compare a cancelled turn, a long-running tool and a source that stopped reporting. Silence alone cannot establish that an agent needs approval. |
| Several agents | Mix Claude Code and Codex with 1, 5 and 10 sessions. Check the oldest wait, a simultaneous error and a completion while the pet is at home or on the desktop. |
| Usage limits | Compare **used** with **remaining** for the same provider and window. Replay a stale reading, a small reset-time correction and a real reset for both periods. |
| Returning to work | Check a terminal, an editor with multiple windows, a standalone app and an unknown host. A click must never pick a window by guesswork. |
| Selection access | In the signed app, try an allowed app and a denied app, then manual paste, an empty clipboard and a secure field. |

Use synthetic events and a controllable clock for repeatable cases. Confirm window and permission behavior in the signed app. Record a failing case before choosing a fix. Add a regression test for each confirmed issue.

### 1.2 · Character and timing

Compare short and long work sessions, waiting and returning to rest at actual speed. Try small changes to gaze, timing and posture on the cube, LM and the paperclip. Keep a variation only if the signal reads clearly at ×2 and under Reduce Motion. Preserve urgent hardware-key prompts.

### 1.3 · Cards and settings

Review the paths people use most often. Find the waiting project, read a long translation on a small display and choose where permission prompts appear. Compare English and Russian with several sessions and after a display change. Remove unnecessary steps while keeping the main action visible.

## Product boundaries

- Show what the source reports. Keep urgent signals legible through unrelated events and let decorative reactions settle on their own.
- Preserve optional Claude Code permission replies, questions, translation, dictation and the weekly recap. Keep project context available through a path or session ID when the host is ambiguous.
- Leave agent management, session renaming, keyboard switching between sessions and a persistent activity history outside this plan.
- Keep a second simultaneous status icon, the moving patch of sunlight and a status hotkey on hold.

Before adding a gesture, ask what it explains without a click, what happens if someone ignores it and whether an existing pose can already convey it.
