# Protection behavior

## Choosing the microphone

MicGuard uses the first available device in this order:

1. The primary microphone.
2. Fallback microphones, in the order you added them.
3. The built-in microphone.
4. A USB microphone.

Bluetooth microphones are never selected by protection. Other inputs, such as virtual devices and iPhone microphones, are used only if you choose them as the primary or a fallback. MicGuard stores each device's stable UID and last known name and keeps them while the device is disconnected. Devices that macOS does not allow as the system input are ignored. If no suitable microphone is available, the system input is left unchanged until one connects.

## Timing

MicGuard listens for changes to the default input and the device list, and waits 250 ms for them to settle. It also checks about every five seconds, which covers sleep, audio service restarts, and settings changed from the command line.

## Pauses

During a pause MicGuard does not change the input. Protection returns within a few seconds of the pause ending, including after sleep or a restart. Turning protection on again ends the pause.

## Notifications

MicGuard sends a notification when it switches the microphone back, uses another one because the primary is not available, finds no suitable microphone, or ends a pause. The same message is shown at most once a minute. A small app, `MicGuard.app` in the settings folder, sends them so that they carry MicGuard's name and icon. It runs only for a moment and is not meant to be opened.

## Files

| File | Contents |
| --- | --- |
| `~/Library/Application Support/MicGuard/config.json` | Settings |
| `~/Library/Application Support/MicGuard/MicGuard.app` | Sends notifications |
| `~/Library/LaunchAgents/local.micguard.agent.plist` | Startup at login |
| `~/Library/Logs/MicGuard.log` | Activity and errors; emptied when it exceeds 1 MB |
| `~/.local/bin/micguard` | The agent's executable for source builds |

## Limitations

Protection applies to the **default system input**. An application that explicitly opens the headset microphone can still switch the headset to its lower-quality mode. MicGuard does not block applications from using devices and cannot guarantee uninterrupted audio quality while the input changes. Select the system input or your primary microphone in that application's settings.

Return to the [project overview](../README.md).
