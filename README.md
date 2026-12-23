# Keyloom

Keyloom is a native macOS editor for the Drop CSTM65. Click a key to change what it does, give it a second action with Fn, or adjust the RGB lighting. Changes go directly to the keyboard over USB. No account, background service or firmware flash is required.

## Compatibility

| Hardware | Support |
| --- | --- |
| Drop CSTM65 with compatible XAP 0.3 firmware | Edit keys, layers and lighting. The tested layout has 67 keys, eight layers and 44 lighting effects. |
| Other XAP 0.3 keyboards | Experimental, read-only inspection when the device provides a compatible 64-byte interface and layout. |
| VIA, Vial or other firmware without XAP | Unsupported. |

Connect one XAP keyboard at a time. Keyloom checks the device identity, layout and capabilities before enabling edits. It protects Esc, Fn and sensitive firmware actions. Restoring individual defaults requires a recognized CSTM65 firmware version.

## Build and run

Use a Mac with macOS 14 or newer and recent Apple command line tools. The project uses SwiftUI, IOKit and the system zlib. There are no packages to download. Builds target the Mac's native architecture.

From the repository root, run

```sh
./build.sh test
./build.sh
open .build/Keyloom.app
```

The test suite uses a simulated keyboard. To inspect a connected board without changing settings, run `./build.sh probe`. The app is locally ad hoc signed. To keep it, drag `.build/Keyloom.app` into Applications.

## Set up a shortcut

1. Connect the keyboard by USB and click **Refresh** if needed.
2. Click **K**, select **Fn + K**, then choose **Assign key → Media → Play/Pause**. K still types normally. Click the on-screen **Fn** key to see all Fn shortcuts.
3. Check the orange dots for pending edits. **Undo edit** returns to the saved assignment. **Restore default** stages the original action for that key and layer.
4. Choose **Apply to keyboard**. For key changes, tap Esc on the physical keyboard within five seconds of the prompt. Keep the keyboard connected until verification finishes.

For shortcuts such as ⇧⌘S, assign S and select Shift and Command. **Inherit** uses the active layer below. Cyan dots mark customized assignments.

## Lighting and profiles

Use **Lighting → Solid** to pick a color, or choose an effect and adjust its speed and brightness. Some effects generate their own colors. The keyboard drawing previews the tint. Lighting applies to the whole keyboard.

**Profiles** saves the current draft as JSON or loads a compatible profile for review. Keyloom saves a local backup before writing changes. A disconnected cable can leave a partially applied keymap. If that happens, reconnect, refresh, then choose **Profiles → Load profile or backup**. Select a pre-change backup, review it and apply it.

Backups live in `~/Library/Application Support/Keyloom/Backups` and cover key assignments and RGB settings. Keep them private. The app does not record typing or send profiles anywhere.

## Contributing

Run the tests before proposing a change. For compatibility reports, include the model, firmware and macOS versions, steps to reproduce, and the expected and observed results. Omit serial numbers, personal paths, raw USB reports and profile files. Keep new keyboard models read-only until their layout, unlock sequence, changes and recovery are verified on hardware.

Keyloom is an independent project. It does not bundle firmware. See the [XAP protocol reference](https://github.com/Massdrop/qmk_firmware/blob/feature/riot_xap/docs/xap_0.3.0.md) for the commands the keyboard supports.

## License

[MIT](LICENSE)
