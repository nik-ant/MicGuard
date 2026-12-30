# Usage

## Installation

### Homebrew

```sh
brew install nik-ant/tap/micguard
micguard
```

Then choose **2** and enter the number of your microphone. Run MicGuard as your regular user, without sudo.

### From source

1. Run `swift build -c release` in the project folder.
2. Open `MicGuard.command`, or run `.build/release/micguard` in a terminal.
3. Choose **2** and enter the number of your microphone.

When MicGuard runs from the `.build` folder, turning protection on copies the executable to `~/.local/bin/micguard`, and the background agent uses that copy. Cleaning or moving the project does not affect protection. An executable in any other location is used where it is, so put it in a permanent place first.

The commands below assume that `~/.local/bin` is in your `PATH`. Otherwise use the full path, `~/.local/bin/micguard`.

## Updating

With Homebrew:

```sh
brew upgrade micguard && micguard service install
```

From source:

```sh
swift build -c release && .build/release/micguard service install
```

Your settings are kept.

## Menu bar icon

| Icon | Meaning |
| --- | --- |
| Filled microphone | Protection is on |
| Dimmed microphone outline | Protection is off |
| Pause symbol | Protection is paused |
| Warning triangle | Protection needs attention, for example no suitable microphone is connected |

- **Primary Microphone** lists the microphones you can choose. Choosing one turns protection on.
- **Use _headset_ for 1 Hour** pauses protection and selects a Bluetooth microphone.
- **Pause Protection** pauses for 30 minutes, or 1, 2, or 4 hours. **Resume Protection** ends the pause.
- **Turn Protection On / Off** changes protection and keeps your microphone choices.
- **Notifications** turns notifications on or off, and **Open Log** opens the log file.
- **Quit MicGuard…** turns off protection and startup at login.

Add fallback microphones in the terminal menu. Hide the icon with `micguard icon off`; protection keeps working without it.

## Terminal menu

Run `micguard` without arguments. The menu shows whether protection is on and lists every microphone with its type and role. Choose:

- **1** to turn protection on or off.
- **2** to choose the primary microphone and turn protection on.
- **3** and **4** to add or remove a fallback microphone.
- **5** to show recent activity.
- **p** to pause or resume protection.
- **n** and **i** to turn notifications or the menu bar icon on or off.
- **6** to stop MicGuard and disable startup at login.
- **7** to uninstall.
- **0** to close the menu. Protection keeps running.

Set `NO_COLOR=1` to disable colors.

## Commands

```sh
micguard list                        # microphones and their UIDs
micguard set 'UID'                   # choose the primary microphone
micguard fallback add 'UID'
micguard fallback remove 'UID'
micguard fallback clear
micguard lock                        # turn protection on
micguard unlock                      # turn protection off
micguard pause 30m                   # or 2h, up to 24h; one hour by default
micguard resume
micguard notifications off           # or on
micguard icon off                    # or on
micguard status
micguard logs
micguard service install             # update or repair the agent
micguard service uninstall
micguard stop
micguard uninstall
```

`set` and `fallback add` accept a UID, the current numeric ID, or an exact, unique name. Quote names and UIDs that contain spaces. `micguard daemon` runs the background process in the foreground for troubleshooting; stop the agent first.

## Stop and uninstall

`micguard stop` turns protection off, ends the background process, and disables startup at login. Your microphone choices are kept.

`micguard uninstall` also deletes the settings, the log, the notification app, the running executable, and the copy in `~/.local/bin`. It asks you to type `DELETE` first. The project folder is kept. For a Homebrew installation it runs `brew uninstall micguard`. Running only `brew uninstall micguard` leaves the background agent and settings behind.

## Troubleshooting

- **No icon in the menu bar:** run `micguard status`. If the agent is loaded, run `micguard icon on` and check whether macOS hides the icon because the menu bar is full.
- **No notifications:** allow **MicGuard** in System Settings > Notifications. If MicGuard could not create its notification app, they appear under **Script Editor** instead; run `micguard service install` to try again.
- **The microphone does not switch back:** check that protection is on and not paused, then read `micguard logs`.
- **Unreadable settings:** run `micguard stop`. The damaged file is kept as `config.invalid.json`, and the settings are reset.

Remove device names from logs before sharing them; they may contain your name.

Return to the [project overview](../README.md).
