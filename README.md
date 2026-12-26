<p align="center">
  <img src="docs/images/showreel.png" width="240" alt="Pixel Pet: idle, hop, typing while agents work, alert when one waits, a somersault when a long task finishes">
</p>

<h1 align="center">Pixel Pet</h1>

<p align="center">
  <a href="https://github.com/DiRaiks/pixel-pet/actions/workflows/ci.yml"><img src="https://github.com/DiRaiks/pixel-pet/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/DiRaiks/pixel-pet/actions/workflows/release.yml"><img src="https://github.com/DiRaiks/pixel-pet/actions/workflows/release.yml/badge.svg" alt="Release"></a>
  <a href="https://github.com/DiRaiks/pixel-pet/releases/latest"><img src="https://img.shields.io/github/v/release/DiRaiks/pixel-pet?label=download" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-blue?logo=apple" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-6.2-orange?logo=swift&logoColor=white" alt="Swift 6.2">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/DiRaiks/pixel-pet" alt="MIT License"></a>
</p>

<p align="center">
  A pixel-art companion for macOS. See which Claude Code and Codex sessions are working at a glance.<br>
  Notice when Claude Code needs an answer. Reply where you work or handle a permission request in the pet’s card.<br>
  Check usage limits, ask a quick question, translate text or let the pet rest in the MacBook notch.
</p>

<p align="center">
  <img src="docs/images/looks.png" width="792" alt="Eight colors: lavender, mint, peach, graphite, sky, sakura, vanilla, night"><br>
  <img src="docs/images/accessories-1.png" width="600" alt="Accessories: glasses, headphones, cap, beanie, crown, bow"><br>
  <img src="docs/images/accessories-2.png" width="504" alt="Accessories: flower, propeller hat, sunglasses, scarf, mustache">
</p>

<p align="center">
  <img src="docs/images/lm.png" width="120" alt="LM, a round drop under a diamond, typing and hopping"><br>
  The cube nods as it types. <b>LM</b> lifts his diamond, then follows it into the air when a task finishes.<br>While idle, LM sometimes catches a drop or melts into a puddle.<br>
  <img src="docs/images/lm-drip.png" width="120" alt="LM catches a drop on his diamond">
  <img src="docs/images/lm-melt.png" width="120" alt="LM melts into a puddle and gathers back up">
</p>

<p align="center">
  <img src="docs/images/clip.png" width="120" alt="The paperclip, a bent wire with two round eyes, typing and hopping"><br>
  The <b>paperclip</b> looks to the side before it leans, then springs upright to celebrate. It comes in all eight colors.<br>
  <img src="docs/images/clip-looks.png" width="600" alt="The paperclip in lavender, mint, peach, graphite, sky, sakura, vanilla and night">
</p>

[What changed in 1.0.0](CHANGELOG.md) · [Roadmap](docs/ROADMAP.md) · [Privacy and security](SECURITY.md)

## Contents

- [What it does](#what-it-does)
- [Install](#install)
- [Agents](#agents): [blocks](#agent-blocks), [status panel](#status-panel), [permission requests](#permission-requests), [notifications](#notifications), [cube states](#cube-states), [at the keyboard](#at-the-keyboard)
- [Your day](#your-day): [breaks](#breaks), [calls](#calls), [weekly recap](#weekly-recap)
- [Ask and translate](#ask-and-translate)
- [Reacting to the Mac](#reacting-to-the-mac)
- [Noticing what you do](#noticing-what-you-do)
- [Examples](#examples)
- [Reference](#reference): [mouse](#mouse), [hotkeys](#hotkeys), [menu bar](#menu-bar), [settings](#settings)
- [What it changes on your Mac](#what-it-changes-on-your-mac), [uninstall](#uninstall), [troubleshooting](#troubleshooting)

## What it does

<table>
<tr>
<td width="25%" align="center"><img src="docs/images/working.png" width="120" alt="Typing while agents work"></td>
<td><b>Agents at a glance.</b> Each running session is a small block next to the cube: Claude Code on the right, Codex on the left. Teal means working, amber means waiting for you, red means failed. The cube types on its keyboard while any agent works. Click the cube to see what each agent is doing now, with a timer.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/alert.png" width="120" alt="Bouncing with an exclamation mark"></td>
<td><b>When Claude Code needs you.</b> A “!” means a permission request and a “?” means a question. Answer in the original app, or use the optional permission card to review the request and choose Allow or Deny. If the pet is out of sight, it can send a silent notification.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/flip.png" width="120" alt="Somersault with confetti"></td>
<td><b>Celebrates finished work.</b> It jumps when a turn with 20 seconds or more of work ends. After a task of 10 minutes or more, it does a somersault with confetti. If several tasks finish during the same jump, each block turns green without restarting the jump.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/low-limit.png" width="120" alt="Pale and sweating with the body drained"></td>
<td><b>Limits.</b> The status panel and the menu show your 5-hour and weekly usage. As you use up the 5-hour window, the cube empties from the top. Near the limit, it turns pale and sweats.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/swallow.png" width="120" alt="Mouth open for a file, then swallowing it"></td>
<td><b>Questions, also about a file.</b> ⌃⌥K opens a card next to the cube where you ask Claude. Drop a file on the cube and it swallows it: the card opens with the file attached. ⌃⌥T translates the selected text.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/break.png" width="120" alt="Yawning, then holding up a steaming mug"></td>
<td><b>Breaks and your week.</b> After an hour without a break, it holds up a steaming mug. On Monday it reads a newspaper: a recap of what your agents did last week.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/home.png" width="120" alt="The pet follows work with its eyes and peeks out with a question mark"></td>
<td><b>Home in the notch.</b> Drop it anywhere along the top edge of a screen and it goes into the notch. On a display without a notch, it goes into a small burrow. Its eyes follow the work, smile when a task finishes and close during sleep. It peeks out with one sign when you’re needed. Look for an exclamation mark for permission, a question mark, a red cross for an error or a clock for a call.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/touch.png" width="120" alt="Holding up a YubiKey, then a check mark"></td>
<td><b>Touch your YubiKey.</b> When a GPG signature (for example, a signed commit) waits for you to touch the key, the cube holds up a small YubiKey with a blinking pad. After you touch the key, it shows a check mark.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/meeting.png" width="120" alt="Headset on, an alarm clock ringing"></td>
<td><b>Calls.</b> With "Remind about calls" on, it puts on a headset 5 minutes before a meeting that has a call link. In the last minute, an alarm clock rings.</td>
</tr>
<tr>
<td align="center"><img src="docs/images/sleep.png" width="120" alt="Asleep in a nightcap"></td>
<td><b>Desktop life.</b> Its eyes follow the cursor. It falls asleep when you are away, and yawns or rolls now and then. It gets shy when you hover over it and angry when you click it too often. It reacts to your Mac: headphones, music, a call, heat, a screenshot. When no agent works, it also reacts to what you do: typing, a game or a video, a USB stick, the keyboard layout.</td>
</tr>
</table>

The pet runs on your Mac. You choose which agents to follow. Questions, Claude translation and Claude limit checks use the Claude CLI. Codex limit checks use the Codex CLI. The downloaded app checks GitHub for updates daily by default. See [what leaves your Mac](SECURITY.md#network-access).

> The interface is in English by default. Settings → General → Language switches it to Russian.

## Install

The [1.0.0 download](https://github.com/DiRaiks/pixel-pet/releases/tag/v1.0.0) requires **macOS 26 or later on Apple silicon**. The DMG contains an arm64 build. Intel builds from source are unverified.

**Download** `PixelPet-<version>.dmg` from the [latest release](https://github.com/DiRaiks/pixel-pet/releases/latest). Open it and drag Pixel Pet into Applications. Apple has notarized both the app and the disk image.

**Updates.** Click the pet when the floating box appears or use the menu’s **Check for Updates…** command. After a restart on the desktop, the pet climbs out of its box. If a call is starting, it finishes the jump before ringing for a reminder that is still active. Urgent requests, errors and YubiKey prompts can interrupt the jump. The pet skips it at home, while hidden or dimmed, or while the screen sleeps.

**Or build from source** with Swift 6.2 or later. The Command Line Tools are enough; you don't need Xcode.

```bash
git clone https://github.com/DiRaiks/pixel-pet.git
```

```bash
cd pixel-pet && ./scripts/install.sh
```

`install.sh` builds a release app bundle, copies it to `~/Applications/PixelPet.app` and starts it. Run it again to update the app in place. If the build fails, the running copy stays as it is. A build from source doesn't check for updates: pull and run `install.sh` again.

### Choose the features you need

- **Claude Code.** Use **Connect to Claude Code…** to install hooks. Pixel Pet backs up `~/.claude/settings.json` first. See [what changes](#what-it-changes-on-your-mac). Questions, translation via Claude and Claude limit checks require a signed-in `claude` CLI and use your Claude quota.
- **Codex.** **Settings → Agents → Show Codex sessions** is on by default. The pet follows local session files. A native Codex CLI enables additional limit checks.
- **Translation.** Press ⌃⌥T to translate selected text. You can [grant access to specific apps or paste manually](#ask-and-translate). Apple Translation can download missing language packs.

An existing Claude Code session appears when its next event reaches the pet.

## Agents

### Agent blocks

Agent blocks stack next to the cube, one per session: Claude Code on the right, Codex on the left.

<p><img src="docs/images/claude-and-codex.png" width="120" alt="Two Codex blocks on the left, three Claude Code blocks on the right"></p>

| Block | Meaning |
|---|---|
| Teal, spinning | Working |
| Amber, steady by default | Waiting for you |
| Red | Failed |
| Grey | Idle |
| Green flash | Just finished |
| Dot on a block | Subagents are running |
| Ellipsis on top | More than 5 sessions on that side. Waiting sessions get priority for the 4 visible blocks. The dots turn amber when all 4 are waiting |

Pixel Pet reads Codex session files for activity. It cannot infer approval requests from those events, so Codex blocks do not turn amber. Answer Codex prompts in the original app.

### Status panel

Click the cube to open the status panel. The oldest wait gets a highlighted row and a quick action. Expand any other session for its actions and details.

Switch between **5 hours** and **7 days** to see how much each provider used and when its window resets. Pixel Pet shows **used** quota. If a provider shows 24% remaining, compare that with 76% used for the same period and reset time. A **!** on either period warns of high usage even while you’re looking at the other one.

Click **!** or **?** to bring the current permission request forward or see the waiting sessions. The panel counts every wait across both columns and lists the oldest wait first, then other waits, recent errors and running sessions. Expand **Finished** to see completed turns. Only the session list scrolls, so the limits stay in view.

<p><img src="docs/images/status-card.png" width="396" alt="Status panel with two pixel-pet projects, a waiting command and an Open Zed button"></p>

- Each row shows the project, status and timer, then the agent and host app when known. A short folder path distinguishes duplicate project names. Choose **Agents → Show folder path** to show paths always or only on click. Short IDs distinguish sessions when their folder labels match.
- Click a row to see the full path, session ID, model, context usage, subagents and turn details when available. Codex reports the turn's timer, with no tool details.
- **Open Zed**, **Open Terminal** and similar buttons bring the running app forward. Pixel Pet checks for a single window before switching. In a tabbed window, use the folder and session ID to identify the right tab. Pixel Pet never opens a new project.
- If the host is unknown, closed, has several windows or the window count is unavailable, use **Copy path** or **Copy ID**. Only these buttons change the clipboard.

### Permission requests

Open **Settings → Agents → Claude Code permissions**. **In the original app** lets Claude Code ask immediately. The status panel still shows the waiting session, a short preview and a way back.

With **In the pet’s card** (the default), a card opens next to the cube when Claude Code asks for permission. It shows what the agent wants to do and the model's one-line reason. The command, file or URL is in large text. Other tool parameters are in small `key: value` lines below it. You can scroll long commands inside the card.

<p><img src="docs/images/permission-card.png" width="400" alt="Permission card: Claude Code wants to run a command, with the proposed rule, Answer in Zed, Deny and Allow"></p>

- **Allow** / **Deny** answer at once. The agent continues, or gets the refusal.
- **Don't ask again** appears when Claude Code offers a rule for the request, like "Yes, don't ask again" in the terminal. Check the box to review the proposed rules and their destination before allowing.
- **Answer in Terminal / Zed / Claude** (or ✕) gives the request back. Claude Code asks in the usual place, and Pixel Pet brings the host forward when a single running instance has one window.
- Several requests show one at a time ("1 of 2").

Details:

- In a terminal or editor, Claude Code doesn't show its own prompt while the card waits. After one minute without an answer, it does.
- The Claude app shows its own dialog at the same time. You can answer in either place; the first answer counts and the other one closes.
- The card waits only while the cube is on screen: not hidden, not covered, not in do-not-disturb.
- The buttons start to work half a second after a request appears, so a click meant for something else can't answer it.
- The full command appears in the permission card. The session row shows a short preview. Commands and full paths stay out of notifications and the event log.
- Codex requests are not supported: Codex approvals don't reach the pet.

### Notifications

By default, the pet sends silent agent banners when it is hidden, covered or behind a fullscreen app.

- **Needs permission** or **asks a question**, unless the permission card already shows it.
- **Done**, after a turn of 20 seconds or more of work, with how long it worked and how many steps it took.
- **Stopped with an error.**

**Touch your YubiKey** has its own switch under **Settings → Notifications → Also send a YubiKey banner**. It can appear while the pet is visible or in Do Not Disturb, even with agent banners off.

Each session has at most one notification. A new one replaces the old one. It goes away when the session works again, gets its answer or ends (the YubiKey one: when you touch the key). A session notification brings its app forward only when a single running instance has one window. Otherwise, the pet shows the session details while the session is still tracked.

Notification Center keeps a history. Agent banners show the project and event without the command, file or question. In **Settings → Notifications → Agent banners**, choose **Off**, **When the pet is hidden** or **Always**. The pet’s Do Not Disturb mode suppresses agent banners. macOS notification permissions and Focus also apply.

### Cube states

The states are in priority order: a higher one wins.

| | State | Meaning |
|---|---|---|
| <img src="docs/images/error.png" width="80" alt=""> | **Error**: shakes, then gets dizzy | An agent's turn failed in the last 3 seconds |
| <img src="docs/images/alert.png" width="80" alt=""> | **Alert** · one hop, then a steady "!" even when another agent finishes | An agent waits for permission: a command or file change to approve |
| <img src="docs/images/question.png" width="80" alt=""> | **Question**: leans in under a "?" | An agent waits for an answer: a question, a plan to approve, or a turn that ended with a question |
| <img src="docs/images/break.png" width="80" alt=""> | **Break**: a steaming mug | An hour at the Mac without five minutes away (see [Breaks](#breaks)) |
| <img src="docs/images/exhausted.png" width="80" alt=""> | **Spent**: lies flat, a clock ticking | The selected meter has reached 100% and no agent is working |
| <img src="docs/images/low-limit.png" width="80" alt=""> | **Low limit**: pale, sweating | 5-hour usage is 85% or more, or weekly usage is 90% or more |
| <img src="docs/images/working.png" width="80" alt=""> | **Working**: types in bursts of different length, looks up at the screen between them | At least one agent is working |
| <img src="docs/images/newspaper.png" width="80" alt=""> | **News**: reads a newspaper | The weekly recap is ready. Click to open it (see [Weekly recap](#weekly-recap)) |
| <img src="docs/images/idle.png" width="80" alt=""> | **Idle**: breathes, blinks, looks around | Nothing is happening |
| <img src="docs/images/tired.png" width="80" alt=""> | **Tired**: droopy, a red battery | Idle on a MacBook with 20% battery or less, not plugged in |
| <img src="docs/images/wake.png" width="80" alt="The cube wakes up and stretches"> | **Sleep** and a stretch on waking | Idle, and you have been away longer than the sleep setting |

Two things come before all of these: a YubiKey waiting for a touch, and a file held over the cube. A call that is about to start comes right after Question.

<p><img src="docs/images/desk-gestures.png" width="100" alt="The cube responds to a stroke and a click while continuing to type"><br>
During work, petting gets a short purr and clicking gets a small hop. The keys keep moving.</p>

The cube also plays short one-time animations:

| <img src="docs/images/celebrate.png" width="80" alt=""> | <img src="docs/images/flip.png" width="80" alt=""> | <img src="docs/images/hop.png" width="80" alt=""> | <img src="docs/images/dragged.png" width="80" alt=""> |
|:---:|:---:|:---:|:---:|
| A turn with 20 s+ of work finished | A task of 10 min+ finished | You clicked it | Dragged, then dropped |
| <img src="docs/images/yawn.png" width="80" alt=""> | <img src="docs/images/tumble.png" width="80" alt=""> | <img src="docs/images/shy.png" width="80" alt=""> | <img src="docs/images/angry.png" width="80" alt=""> |
| Idle: a yawn | Idle: a roll (LM: a drop or a puddle) | Cursor rests on it for 2 s | 5 clicks in 3 s |
| <img src="docs/images/refill.png" width="80" alt=""> | <img src="docs/images/spawn.png" width="80" alt=""> | <img src="docs/images/compact.png" width="80" alt=""> | <img src="docs/images/thrown.png" width="80" alt=""> |
| The 5-hour limit reset | Subagents start, and come back | Claude compacts its context | Thrown hard into a wall |
| <img src="docs/images/dizzy.png" width="80" alt=""> | <img src="docs/images/late-night.png" width="80" alt="The pet takes a sip of tea by candlelight"> | <img src="docs/images/swallow.png" width="80" alt=""> | <img src="docs/images/shake-head.png" width="80" alt=""> |
| Shaken while dragged | Night work from 10 pm to 5 am · a candle and tea | A file dropped on it: swallowed | A folder or an app dropped on it |
| <img src="docs/images/hookah.png" width="80" alt=""> | <img src="docs/images/wave.png" width="80" alt=""> | <img src="docs/images/launch.png" width="80" alt=""> | <img src="docs/images/purr.png" width="80" alt=""> |
| A hookah break | One wave after a minute with the original “!” or “?”. Enable repeated alerts for another wave every 45 seconds. | An agent's `git push` succeeded: a rocket | Petted: move the cursor back and forth over it |
| <img src="docs/images/sneeze.png" width="80" alt=""> | <img src="docs/images/pumpkin.png" width="80" alt=""> <img src="docs/images/pumpkin-night.png" width="80" alt="A jack-o’-lantern beside the keyboard at night, with tea and a candle"> | <img src="docs/images/fir.png" width="80" alt=""> <img src="docs/images/fir-night.png" width="80" alt="A fir tree on the left and a candle on the right at night"> | <img src="docs/images/late-night-candle.png" width="80" alt="A time lapse of the candle burning down"> |
| Idle: a sneeze | October 25–31: a jack-o'-lantern | December 20 – January 7: the fir tree lights up when the pet lands a hop | The candle burns down in four stages. On festive nights it moves to the right of the keyboard |

- When you plug in the charger, the tired cube shows a lightning bolt.
- About one in four idle animations is a hookah break. About one in three big finished tasks is also followed by one. About one hookah break in four ends in one big cloud instead of smoke rings. Turn them off with "Hookah breaks" in Settings.
- At home the eyes show work, sleep or a brief smile when a task finishes. The pet peeks out for requests, questions, errors, imminent calls and YubiKey prompts.

### At the keyboard

When the cube is hidden, covered or the screen is asleep, it skips missed gestures. When it dims over a fullscreen app, it keeps typing and showing requests, call reminders and the YubiKey prompt. It skips celebrations and typing breaks. If you enabled repeated alerts, the cube still waves while dimmed.

When an agent starts work, the cube drops its idle gestures and starts typing in bursts. The first short pause comes after 45–120 seconds of typing. Later pauses come every 75–150 seconds. The cube reads a line while the desk has no mug and takes a sip once the mug is visible. After 30 minutes of work it takes a breath in place of a typing sprint. When an agent block changes (one finishes, fails or appears), the cube looks at that side.

A bubble above its head shows what the latest Claude Code agent is doing: running a command, searching, reading or editing. The bubble goes away between tools. Codex and MCP tools show no bubble.

| <img src="docs/images/tool-run.png" width="80" alt=""> | <img src="docs/images/tool-search.png" width="80" alt=""> | <img src="docs/images/tool-read.png" width="80" alt=""> | <img src="docs/images/tool-edit.png" width="80" alt=""> |
|:---:|:---:|:---:|:---:|
| A command (Bash) | Searching (Grep, Glob, WebSearch) | Reading (Read, WebFetch) | Editing (Edit, Write) |

| <img src="docs/images/work-read-line.png" width="80" alt=""> | <img src="docs/images/work-sip.png" width="80" alt=""> | <img src="docs/images/work-stretch.png" width="80" alt=""> | <img src="docs/images/work-think.png" width="80" alt=""> | <img src="docs/images/work-rush.png" width="80" alt=""> | <img src="docs/images/work-exhale.png" width="80" alt=""> | <img src="docs/images/work-glance.png" width="80" alt=""> |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| Reading a line | A sip | A stretch | An idea | Fast typing | A deep breath | A glance at a block |

The longer the agents work, the more items appear on the desk: a coffee mug after 10 minutes of work, a headband after 30. The time adds up across turns and agents. Pauses of up to 10 minutes (when you read an answer or write the next message) don't count, and don't clear the desk. A longer pause clears it.

<img src="docs/images/work-props.png" width="300" alt="Typing with nothing on the desk, with a mug, and with a mug and a headband">

The more agents work at the same time (Claude Code and Codex together), the harder the cube types:

- 2–3 agents: two keys at a time, a drop of sweat.
- 4–5 agents: three keys, red cheeks, sweat on both sides, out of breath.
- 6 or more: steam from the top, sparks from the keys, and it shakes with each key press.

<img src="docs/images/work-strain.png" width="400" alt="Typing with 1, 3, 5 and 7 agents at work: more keys, sweat, then steam and sparks">

Short reactions follow **Behavior → Cursor and windows** and macOS Reduce Motion. At ×2, desk props disappear when four or more agents work at once, or whenever **Fewer details at ×2** is on.

## Your day

### Breaks

After an hour at the Mac without five minutes away, the cube yawns, stretches and holds up a steaming mug. If an agent is still working, the keys keep lighting up under the reminder.

<img src="docs/images/break-desk.png" width="100" alt="The mug stays visible while the cube types">

- Click it for "later": the reminder comes back in 15 minutes.
- If you do nothing, the mug goes away after 3 minutes and comes back 20 minutes later, until you take a break.
- Five minutes away resets the count and pauses idle gestures. When you return to an idle cube after a reminder, it stretches once if it slept, or hops if it stayed awake.
- The mug doesn't show over an agent that needs you, an error, a fullscreen app or do-not-disturb.
- The status panel shows "No break for N" when the reminder is close.
- Any keyboard or mouse input counts as work (the same idle time the cube uses to fall asleep). The app doesn't look at what you do.

Under Settings → Notifications, choose a break every 45, 60 (default) or 90 minutes, or turn the reminder off.

### Calls

Turn on **Settings → Notifications → Remind me about calls** and the cube reads your Mac's calendars. 5 minutes before a meeting with a call link, it puts on a headset and an alarm clock ticks next to it. In the last minute, the clock rings and the cube bounces twice. Then it blinks and glances up at the ticking clock. From one minute before the call to one minute after it starts, finished tasks leave the reminder in place. A pending question or permission request takes priority. The status panel shows the next call. Click the cube to dismiss the reminder for that call. The setting is off by default. macOS asks for calendar access when you turn it on.

### Weekly recap

The cube keeps daily totals of what the agents did. On Monday morning (from 6:00, or the first time it is on the desk later that week), it opens a newspaper and reads it until you click it. The click opens last week's recap:

<p><img src="docs/images/recap-card.png" width="380" alt="Weekly recap: agent time per day for Claude Code and Codex, top projects, the longest turn, waits and the limit"></p>

- Active time adds up across parallel sessions. Claude Code and Codex share a stacked bar. A separate gold bar shows waits for permissions and answers on the same scale.
- Hover over a day for exact times per agent. A dot means zero recorded time and a dash marks a future day.
- The top three projects by time, and the rest together.
- The longest turn; how long and how often agents waited for you; permissions answered in the cube; the 5-hour limit's peak and how often it ran out; and the change from the week before.

The newspaper comes only if agents worked on at least two days. It waits while something else is going on (work, a waiting agent, do-not-disturb, home). The recap is also in the menu, with a switch to the current week. The totals are stored in `~/.pixelpet/stats.json`: numbers and project folder names only, no commands, files or text, kept for 8 weeks. Turn the recap off under Settings → Notifications. Clear statistics under General.

## Ask and translate

<table>
<tr>
<td width="50%"><img src="docs/images/ask-card.png" alt="Quick question card with a file attached and the answer"></td>
<td width="50%"><img src="docs/images/translate-card.png" alt="Translation card"></td>
</tr>
<tr>
<td><b>Quick question, ⌃⌥K.</b> Ask Claude in a card next to the cube. Type a follow-up while the answer arrives. You can copy each reply or just the code inside a block.</td>
<td><b>Translate the selection, ⌃⌥T.</b> Apple Translation works offline and takes about 0.2 s. “Translate with Claude” sends the original for a second translation. You can stop it and copy either result.</td>
</tr>
</table>

**Quick question.** Press ⌃⌥K, type the question and press Return. Ask follow-up questions in the same card. "New" starts a new conversation. Esc closes the card. Settings → Tools → Claude model sets haiku, sonnet or opus.

**Ask about a file.** Drag a file from Finder, the desktop or Mail onto the cube. It opens its mouth while the file is over it and swallows it when you let go. The question card opens with the file attached and some suggested questions ("What's it about?", "Find bugs", "What's in the picture?"), or you can type your own. Up to 3 files at once.

- Text and code are sent as text, up to 200 000 characters. A longer file is cut, and the card tells you.
- PDFs are sent as text. A scanned PDF is sent as an image of its first page.
- Images are scaled down to 1568 px.
- For folders, archives, apps and other binary files, the cube shakes its head.

The file goes to Claude only inside the question, and only when you send it. Pixel Pet disables Claude’s tools for these questions. Follow-up questions keep the files in the conversation until you click "New".

**Translate text.** Select text in any app and press ⌃⌥T. Text in your language is translated into the other language; text in any other language is translated into yours. With the defaults (Russian and English), English becomes Russian and Russian becomes English. While the translation card is open, the cube talks: <img src="docs/images/talk.png" width="48" alt="" align="center">

For automatic reading, open **Settings → Tools → Access to selected text**. On macOS versions with per-app controls, choose the apps where you want to translate selections. You can change the list later with **Manage apps…**.

If the pet cannot read the selection, copy the text with ⌘C, then choose **Paste and translate** in the card. The button reads the clipboard only when clicked. If the card closes while you copy, press ⌃⌥T again. The card hides the paste button when it detects secure input. Translation uses the first 10,000 characters.

**Speak instead of typing.** Turn it on in Settings → Tools → Dictation. Then press and hold the cube, or press ⌃⌥L. The cube holds a microphone toward you: waves go into it while you speak, and three dots show while you pause. <img src="docs/images/listen.png" width="64" alt="" align="center"> A card shows the words as they are recognized.

- When you hold the cube, listening stops when you let go.
- With ⌃⌥L, it stops when you press ⌃⌥L again, or after a 4-second pause (10 seconds if you said nothing).
- It always stops after 2 minutes.

Then the cube nods, and the card shows the text. You can correct it by hand. "Ask Claude" (Return) sends it to the question card, "Translate" to the translation card, "Copy" to the clipboard.

- macOS recognizes the speech on your Mac with its dictation model, without the network. The model for each language downloads once, the first time.
- It listens in your language from Translation, or in the language you pick in Settings → Tools → Dictation.
- If the question card is open, no separate card opens: the words go into its text field and are sent as a follow-up when you finish. If an answer is still coming, they wait in the field.
- macOS asks for microphone access the first time. The recognizer processes audio locally. Pixel Pet does not save the recording. A submitted question includes the dictated text.

## Reacting to the Mac

The cube also reacts to what your Mac is doing. It reads only on/off signals (where sound goes, whether a mic or camera is in use, the thermal and power state, the network, the theme) and needs no permission. Screenshots are found through Spotlight, so the cube reacts after Spotlight indexes the file, and not at all if indexing is off. Any Bluetooth audio output counts as headphones. "React to the Mac" in Settings turns all of this off.

| <img src="docs/images/mac-headphones.png" width="80" alt=""> | <img src="docs/images/mac-music.png" width="80" alt=""> | <img src="docs/images/mac-on-air.png" width="80" alt=""> | <img src="docs/images/mac-overheated.png" width="80" alt=""> |
|:---:|:---:|:---:|:---:|
| Headphones (Bluetooth or the jack) connected: it puts them on and wears them until you disconnect them | Sound playing for 10 s+: it moves to the beat | A mic or camera in use: it stays quiet under a recording light | The Mac is hot: a thermometer, sweat |
| <img src="docs/images/mac-offline.png" width="80" alt=""> | <img src="docs/images/mac-low-power.png" width="80" alt=""> | <img src="docs/images/mac-battery-full.png" width="80" alt=""> | <img src="docs/images/mac-screenshot.png" width="80" alt=""> |
| No network for 5 s+ | Low power mode | Charged to 100% | A screenshot: flash, then ✌️ |
| <img src="docs/images/mac-dark-mode.png" width="80" alt=""> | <img src="docs/images/mac-light-mode.png" width="80" alt=""> | <img src="docs/images/mac-party-hat.png" width="80" alt=""> | |
| Switched to dark mode | Switched to light mode: sunglasses on | Friday from 5 pm: a party hat | |

- The ongoing states (music, on air, heat, offline, low power) replace only plain idle. Working or waiting agents, errors, calls, sleep and a low battery come first. Idle animations pause during these states.
- Between them, the order is: mic or camera, then heat, the network, low power, music.
- Virtual audio devices (loopback drivers, call apps' own devices) don't count as sound or a mic. When you unplug headphones and a paused player's stream moves to the speakers, that doesn't count as music.
- During a call (on air), the one-time reactions wait.
- Click the cube to hide the current state until it ends (the call, the music, the heat). The next state in line shows, if there is one.
- Headphones replace a hat-like accessory while you wear them.

## Noticing what you do

When no agent works, the cube also reacts to what you are doing. It reads no content and needs no permission. It uses:

- workspace notifications;
- the time since the last key press (never the keys, and only while the cube is on the desk);
- the category of the app in front;
- whether a volume is removable;
- the number of screens;
- the keyboard layout's language.

It reads these while the setting is on. It shows them only when no agent works and do-not-disturb is off. "Notice what I'm doing" in Settings turns all of this off.

| <img src="docs/images/activity-typing.png" width="80" alt=""> | <img src="docs/images/activity-game.png" width="80" alt=""> | <img src="docs/images/activity-video.png" width="80" alt=""> | <img src="docs/images/activity-code.png" width="80" alt=""> |
|:---:|:---:|:---:|:---:|
| You type steadily for a few seconds: keys with letters appear above it and it nods | A game in front: a gamepad | A video player in front: popcorn | Code (a terminal, an editor, Xcode) in front: glasses and a terminal |
| <img src="docs/images/activity-space.png" width="80" alt=""> | <img src="docs/images/activity-app-open.png" width="80" alt=""> | <img src="docs/images/activity-app-quit.png" width="80" alt=""> | <img src="docs/images/activity-layout.png" width="80" alt=""> |
| Four Space switches within 12 s: dizzy | An app opens: its icon bounces, like in the Dock | An app that was open for 30 minutes or more quits: it waves goodbye | The keyboard layout changes: the badge flips, for example EN to RU |
| <img src="docs/images/activity-usb-in.png" width="80" alt=""> | <img src="docs/images/activity-usb-out.png" width="80" alt=""> | <img src="docs/images/activity-display.png" width="80" alt=""> | |
| A USB stick, card or external drive connected (not a disk image) | Ejected: it waves it goodbye | A display connected: a copy of the cube waves from it | |

- The ongoing states (typing, a game, a video, code) replace only plain idle, and come after the Mac's own states (a call, heat, music). Order: a game or a video first, then typing, then code.
- An app in front counts only after you stay in it for 90 seconds.
- Click the cube to hide the current state until it ends. For typing, that is when the keys rest for a minute.
- The one-time reactions play only while no agent works. Each has a limit: dizzy and app open or quit at most every 2 minutes, USB at most every 30 seconds.
- For one minute after launch, wake or unlock, app openings, Space switches and new displays don't count, because login items and displays come back all at once.
- Spotlight, Raycast and other menu-bar apps that come to the front don't count as an app switch.

## Examples

**A typical session.** You start three Claude Code sessions and switch to your browser.

1. Three teal blocks spin next to the cube, and it types on its keyboard. The menu bar shows `3`.
2. One agent asks to run a command it has no permission for. Its block turns amber, the cube bounces with a "!", and a card next to it shows the command. You click Allow without leaving your browser.
3. Twelve minutes later, the longest task finishes. Its block flashes green, and the cube does a somersault.
4. You go to lunch. With nothing running, the cube falls asleep in its nightcap. When you come back, it stretches. If a task starts or needs your attention, the cube shows that right away.

**Busy day, no distractions.** Press ⌃⌥P. The cube goes into the notch and stays there. Only an error or a YubiKey touch request brings it out. Press ⌃⌥P again: it stays home, but peeks out for alerts again. To bring it back to the desk, drag it out or use "Let out on the desk" in the menu.

**Limits in the terminal.** If you have no statusline of your own, connecting adds one for terminal sessions. It sends data to the pet and prints a short line:

```text
Opus · ctx 42% · 5h 18% · 7d 9%
```

**See what the hooks send.** Turn on the event log (menu: "Log events") and watch it while an agent runs:

```bash
tail -f ~/.pixelpet/events.log
```

```text
2026-10-19 14:02:11.348 3f9c1a2b pixel-pet promptSubmitted
2026-10-19 14:02:13.902 3f9c1a2b pixel-pet toolStarted Bash
2026-10-19 14:02:15.117 3f9c1a2b pixel-pet toolFinished Bash
2026-10-19 14:02:15.120 3f9c1a2b pixel-pet permissionRequested
2026-10-19 14:03:40.551 3f9c1a2b pixel-pet stopped
```

The optional log includes short session IDs, project folder names and event names. Some events include model or tool names. Status line entries can include context and usage percentages. Review the log before sharing it.

## Reference

### Mouse

| Action | What happens |
|---|---|
| Click the cube at rest | Opens the [status panel](#status-panel) |
| Click **!** or **?** | Brings the permission card or waiting sessions forward |
| Right-click | Opens the menu (the same as the menu-bar menu) |
| Drag | The pet looks where you drag it. A quick flick throws it across the screen |
| Hover over an idle burrow | After a short pause its eyes follow the cursor when desktop reactions are on |
| Drop anywhere along the top edge of a screen | It moves into the notch, or into the burrow at the top center |
| Drag it out of home | A short pull is enough. It goes back in only if you let go where it was |
| Drop a file on it | It swallows the file and the question card opens with it attached ([ask about a file](#ask-and-translate)) |
| Press and hold it | With listening on, it listens to the mic until you let go. The words go to a card ([speak instead of typing](#ask-and-translate)) |
| Hover over it for 2 s | It gets shy, at most once a minute. Only when it is idle on the desk, **Cursor and windows** is on and no card is open |
| Move the cursor back and forth over it | It purrs. At work, a stroke or click keeps the keyboard visible |
| Click it 5 times in 3 s | It gets angry |
| Click it while it holds up the mug | "Later": the break reminder comes back in 15 minutes |
| Click it while it reads the newspaper | Opens the weekly recap |
| Click it while it gets ready for a call | Dismisses the reminder for that call (the status panel doesn't open) |
| Click it during a Mac or activity state (music, on air, heat, offline, a gamepad, popcorn, code, typing) | Hides that state until it ends |

### Hotkeys

| Keys | Action |
|---|---|
| ⌃⌥K | Ask Claude a quick question. Esc closes the card |
| ⌃⌥T | Translate the selected text |
| ⌃⌥L | Listen to the mic (when turned on in Settings). Press again to finish |
| ⌃⌥P | Do Not Disturb sends the pet home. Errors and YubiKey touch requests still show |

### Menu bar

The menu-bar icon is a small cube with the number of active agents next to it. The menu has:

- the current limits;
- the status panel and the weekly recap;
- ask, translate, listen and do not disturb;
- send home, or let out on the desk;
- show or hide the cube;
- size (×2 to ×6);
- a state picker to preview animations;
- connect or disconnect Claude Code, and add a statusline for the terminal;
- the event log;
- settings and the welcome window;
- quit.

### Settings

Open **Settings** from the menu with ⌘,. Changes apply immediately. **Revert changes** restores just the current section to its values when the window opened. Installing hooks, granting macOS permissions and clearing statistics are separate actions.

<p><img src="docs/images/settings.png" width="760" alt="Appearance settings with a live lavender cube in a scarf, color swatches, size and character controls"></p>

| Section | What you can change |
|---|---|
| **Appearance** | Preview Rest, Work or Sleep at desktop size (×2 to ×6). Click the preview for a hop. The cube keeps its color and accessory when you switch characters. LM keeps his colors. The paperclip has a separate color. You can give each character a scarf independently. The landscape stays in the preview. |
| **Behavior** | Animation pace, repeating alerts, fewer details at ×2, sleep delay, cursor and window reactions, Mac signals, activity and hookah breaks. |
| **Agents** | Connect Claude Code hooks and its terminal status line, choose where to answer, follow Codex, show paths, pick a limit meter and choose how to check Claude limits. |
| **Notifications** | Agent banners, Do Not Disturb (⌃⌥P), YubiKey hints and banners, call reminders, breaks and the Monday newspaper. |
| **Tools** | Claude model for quick questions (⌃⌥K), languages and selection access for translation (⌃⌥T), dictation and microphone access (⌃⌥L). |
| **General** | Interface language, launch at login, updates in the downloaded build, local event log and clearing weekly statistics. |

**Claude limits.** The circular arrow requests a refresh. Each Claude check that runs uses a short Haiku request and consumes Claude quota. A cooldown can delay another check. Manual refresh is the default, including when upgrading. Pixel Pet still accepts limits from the terminal status line and existing Claude requests. Choose **Agents → Refresh Claude limits → Automatically** to also check stale readings at launch, when opening the card and during work.

**Pet’s limit meter.** Claude is the default. Choose Codex or Off to change the fill, low-limit expression and refill animation. The status card and menu still list the available readings. If Codex monitoring is off, a Codex meter stays hidden.

After a permission hop or question tilt, the cube blinks and glances up at the sign. After two bounces for a call, the clock keeps ticking. Turn on **Behavior → Repeat alert animations** to repeat the wave every 45 seconds and keep call reminders moving. At ×2, the cube clears its desk when four or more agents work at once. **Fewer details at ×2** keeps the desk clear even with one agent.

With **Reduce Motion** on in macOS (Accessibility → Display), the cube doesn't jump, get thrown or shake. Cards open without animation. Repeating alert states show one still frame.

Settings are stored in `~/.pixelpet/config.json`. You can edit it by hand while the app is not running:

```json
{
  "accessory" : "headphones",
  "animationPace" : "normal",
  "askModel" : "haiku",
  "automaticClaudeChecks" : false,
  "breakMinutes" : 60,
  "desktopReactions" : true,
  "doNotDisturb" : false,
  "foreignLanguage" : "en",
  "isHome" : false,
  "meterSource" : "claude",
  "nativeLanguage" : "ru",
  "notifications" : "whenHidden",
  "scale" : 4,
  "sessionPaths" : "duplicates",
  "simplifySmall" : false,
  "skin" : "mint",
  "sleepAfterMinutes" : 10,
  "uiLanguage" : "en"
}
```

Missing keys use the defaults. The full list is in [ARCHITECTURE.md](docs/ARCHITECTURE.md#configuration).

## What it changes on your Mac

| Path | What |
|---|---|
| `~/.pixelpet/config.json` | Settings, preferred display, desktop position, last known limits and last launched release version |
| `~/.pixelpet/stats.json` | Daily totals for the weekly recap: agent time, turns and steps per project folder, waits, answers in the cube, the 5-hour limit's peak. No text. Kept for 8 weeks. Written at most once a minute |
| `~/.pixelpet/pet.sock` | Unix socket the hooks connect to. Only you can read it |
| `~/.pixelpet/bin/pixelpet-hook` | Hook script. It uses `sh` and `nc` to send the hook JSON to the socket and always exits 0. Only a permission request waits for the pet's answer: up to a minute, or not at all if the pet isn't running, is hidden, is in do-not-disturb or the setting is off. Only for a permission request does the script print the answer |
| `~/.pixelpet/bin/pixelpet-statusline` | Optional statusline for terminal sessions. It prints `Model · ctx N% · 5h N% · 7d N%` |
| `~/.pixelpet/events.log` | Written only when the event log is on. At 1 MB it rotates and keeps one old file, `events.log.1` |
| `~/.claude/settings.json` | One hook entry for each of 13 events, and a `statusLine` entry only if you had none. Before every change, the app writes a backup `settings.json.pixelpet-backup-<ms>`. Other hooks are never changed |
| `~/.claude/projects/-…-T-pixelpet-claude` | Quick-question sessions. The Claude Code CLI writes them in a folder named after `$TMPDIR/pixelpet-claude`, including the text of files you dropped on the cube. Deleted when you start a new conversation, on quit and on launch. Only this exact folder (and the one older builds used for the limits check) is ever deleted |
| `~/.claude/projects/<project>/<session>.jsonl` | Read only: the end of a session's transcript. Read while a permission request waits (to see if you answered in Claude Code itself), and when a working session is quiet for a few seconds (to see if you stopped the turn with Esc, which no hook reports). Only the tool call's result and an "interrupted" line are checked. Nothing is kept |
| Microphone | Only with listening on in Settings, and only while listening (press and hold, ⌃⌥L). macOS recognizes speech on the device. Dictation in an open question card can submit a follow-up to Claude |
| Calendars | Read only, when call reminders are on: events for the next day, kept in memory. Titles are shown in the status panel and never written anywhere |
| System log | Read only, one message: the smart-card service's "Time extension received", through a filtered `log stream` that stops when the app quits |
| What you do | Read only, while "Notice what I'm doing" is on: the app in front and its category, apps opening and quitting, Space switches, removable volumes (and whether one is a disk image), the number of screens, the keyboard layout's language, and, while the cube is on the desk, the time since the last key press (never which keys). Nothing is kept or written |
| `~/.codex/sessions` | Read only: the pet follows Codex session files for agent status and limits. Nothing in `~/.codex` is changed |
| `$TMPDIR/pixelpet-claude` | Empty working folder for the pet's own `claude -p` runs |
| Notifications | macOS asks the first time one is sent (banners only, no sound or badge). Notification Center keeps a history, so they show only the project and what happened |
| Updates | Downloaded app only, unless turned off: once a day, a request for `appcast.xml` from the latest GitHub release, with no data about you. Before an update replaces the app, it is checked against Sparkle's EdDSA key built into the app and the same Developer ID. Sparkle keeps its own settings (last check time, a skipped version) in the app's defaults |

To disconnect, use "Disconnect from Claude Code" in the menu. It removes the pet's hook entries, its statusline and both scripts.

**Privacy.**

- The status panel uses session metadata, including working directories, host apps and short previews of the current step. The pet counts windows by owner to decide whether to activate a host. It does not store window titles.
- A permission request's command or file is shown in its card and dropped after you answer.
- Pixel Pet keeps prompt text and tool inputs out of its event log and weekly statistics. The Claude CLI can write quick-question transcripts as described above.
- Files dropped on the cube go to Claude only inside a question you send.
- Codex status comes from local session metadata, turn events, subagent relationships and limit readings.
- ⌃⌥T requests the current selection. If the app does not expose it, the pet may simulate ⌘C. It saves the previous clipboard first and restores it after a successful copy while the source stays active. A late copy or app switch can leave the copied text on the clipboard. See [selection access](SECURITY.md#selection-and-clipboard).

## Uninstall

1. Disconnect Claude Code from the menu.
2. If "Launch at login" is on, turn it off in Settings, so no old entry stays in Login Items.
3. Quit the app.
4. Remove the app and its data (the DMG installs to `/Applications`, `install.sh` to `~/Applications`):

```bash
rm -rf /Applications/PixelPet.app ~/Applications/PixelPet.app ~/.pixelpet
```

Two things stay until you remove them yourself:

- the settings backups, `~/.claude/settings.json.pixelpet-backup-*`;
- the app's entries in System Settings → Privacy & Security → Accessibility, and in System Settings → Notifications.

## Troubleshooting

- **⌃⌥T cannot read the selection.** Check **Settings → Tools → Access to selected text** for the source app. You can also use **Paste and translate**. After rebuilding an ad-hoc signed copy, you may need to remove that copy from System Settings → Privacy & Security → Accessibility and grant it access again. See [development signing](docs/DEVELOPMENT.md#code-signing).
- **No Claude Code blocks appear.** Check that the menu shows "Disconnect from Claude Code": this means the hooks are connected. Then turn on the event log and watch `~/.pixelpet/events.log` while an agent runs.
- **No Codex blocks or limits.** Check **Settings → Agents → Show Codex sessions**. Activity comes from `~/.codex/sessions`. For an explicit limit check, Pixel Pet looks for a native `codex` executable on `PATH`, inside ChatGPT.app or Codex.app, or in `~/.codex/packages/standalone/releases`. A Node wrapper alone is insufficient.
- **Claude limits show "unknown".** Use the refresh button for a short Haiku request, or connect the terminal status line. Check that Claude Code is installed and signed in.
- **No notifications.** Settings → Notifications shows if macOS has turned them off for Pixel Pet, with a button to System Settings. With **When the pet is hidden**, they come only while the cube is hidden, covered or behind a fullscreen app.
- **A hotkey does nothing.** Hotkeys are global. If another app already uses the key combination, Pixel Pet can't register it. It only writes `hotkey N not registered` to the unified log.
- **The cube doesn't show the YubiKey.** The app reads the touch request from the macOS smart-card service. GnuPG uses this service when it talks to the key through PC/SC (the usual setup on macOS). If `scdaemon` uses GnuPG's own CCID driver instead, nothing reaches the system log. FIDO2 touches (`sk-` SSH keys, passkeys) are not supported yet.
- **No call reminders.** The cube reads only the calendars macOS knows about. Apps with their own sync (for example, Notion Calendar) don't put their events there. Add the same Google or Microsoft account in System Settings → Internet Accounts with Calendars on. **Settings → Notifications → Calendars** shows how many calendars the cube can see. Only events with a call link (Zoom, Meet, Teams, Webex, Jitsi, Whereby, FaceTime, Slack huddles) count. All-day, cancelled and declined events don't count.
- **Translation says the language is not installed.** Use the download button in the card, or open System Settings → General → Language & Region → Translation Languages.

## Documentation

- [Architecture](docs/ARCHITECTURE.md): modules, data flow and how states are chosen.
- [Development](docs/DEVELOPMENT.md): building, testing, debug flags and conventions.
- [Changelog](CHANGELOG.md) and [roadmap](docs/ROADMAP.md).
- [Contributing](CONTRIBUTING.md) and [reporting a security issue](SECURITY.md#report-a-vulnerability).
- The original [animation prototype](docs/prototype/sprites.html). It opens in a browser.

## License

The code is released under the [MIT License](LICENSE). LM's look is based on a mascot that belongs to its owners. The license covers the code that draws it, not the character itself.
