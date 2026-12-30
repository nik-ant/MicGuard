<div align="center">
  <img src="assets/icon.svg" alt="MicGuard icon" width="128" />
  <h1>MicGuard</h1>
  <p><strong>Your Mac's microphone stays where you put it.</strong></p>
  <p>A small macOS utility that keeps the system input off Bluetooth headsets.</p>
  <p>
    <img alt="macOS: 13 or later" src="https://img.shields.io/badge/macOS-13%2B-00485b?style=flat-square" />
    <img alt="Swift: 5.9 or later" src="https://img.shields.io/badge/Swift-5.9%2B-f05138?style=flat-square" />
    <img alt="dependencies: none" src="https://img.shields.io/badge/dependencies-none-2b8a66?style=flat-square" />
    <a href="LICENSE"><img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-8b5cf6?style=flat-square" /></a>
  </p>
  <p>
    <a href="#features">Features</a> ·
    <a href="#quick-start">Quick start</a> ·
    <a href="#details">Details</a> ·
    <a href="#documentation">Documentation</a> ·
    <a href="#license">License</a>
  </p>
</div>

---

## Features

| Feature | What it does |
| --- | --- |
| 🎙️ **Keeps your microphone** | Switches the system input back when macOS moves it to a Bluetooth headset |
| 🔁 **Fallback order** | Uses your fallback microphones when the primary one is not connected |
| 🖥️ **Menu bar icon** | Shows the current state; choose a microphone or pause in one click |
| ⏸️ **Pause for calls** | Lets you use a headset microphone, then restores protection by itself |
| 🔔 **Notifications** | Tells you when the microphone was switched and why |
| 🔒 **No audio recording** | Only reads the device list and changes the default input |

## Quick start

Requires macOS 13 or later and Xcode 15 or later.

1. Install MicGuard with [Homebrew](https://brew.sh):

   ```sh
   brew install nik-ant/tap/micguard
   ```

2. Run `micguard` in a terminal.
3. Choose **2**, then enter the number of your microphone. Protection turns on, and the MicGuard icon appears in the menu bar. You can close the terminal.

To build from source without Homebrew, see [Usage](docs/USAGE.md#from-source).

To use a headset microphone for a call, click the icon and choose **Use _headset_ for 1 Hour**.

See [Usage](docs/USAGE.md) for the menu, commands, updating, and uninstalling.

## Details

<details>
<summary><strong>Overview</strong></summary>

When a Bluetooth headset connects, macOS may make its microphone the system input, which can switch the headset to a lower-quality audio mode. MicGuard runs in the background and keeps the input you chose.

- **Choose once:** MicGuard remembers the device itself, so reconnecting it does not matter.
- **Stay in control:** virtual devices and iPhone microphones are used only if you choose them.
- **Start at login:** a user LaunchAgent keeps protection running without administrator rights.
- **Find problems:** read recent activity with `micguard logs`.

</details>

<details>
<summary><strong>Behavior and limits</strong></summary>

MicGuard selects the primary microphone, then your fallbacks in order, then the built-in microphone, then a USB microphone. It reacts to CoreAudio events and also checks every five seconds.

Protection applies to the **default system input**. An application that opens the headset microphone directly can still switch the headset to a lower-quality mode. Select the system input in that application as well.

Read [Protection behavior](docs/PROTECTION.md) for selection rules, timing, pauses, and files.

</details>

<details>
<summary><strong>Development</strong></summary>

Run the tests from the project folder:

```sh
swift test
```

The tests cover microphone selection, settings, pauses, notification rules, the agent path, and menu contents. They do not change the system microphone or the installed agent, and they do not verify behavior with real Bluetooth devices.

`Sources/MicGuardCore` contains the tested logic. `Sources/MicGuard` contains CoreAudio access, the agent, the menu bar icon, and the command line. For the Homebrew formula and releases, see [Homebrew](docs/HOMEBREW.md).

</details>

## Documentation

- [Usage](docs/USAGE.md) — menu bar icon, terminal menu, commands, and troubleshooting.
- [Protection behavior](docs/PROTECTION.md) — selection rules, timing, pauses, and limitations.
- [Homebrew](docs/HOMEBREW.md) — installing, updating, and publishing a release.

## License

Released under the [MIT License](LICENSE).

Inspired by [MicLock](https://github.com/WantbeFree/MicLock). MicGuard is an independent implementation.
