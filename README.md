# Keyloom

Keyloom is a native macOS configurator for Drop keyboards running **XAP 0.3**. Remap a key, give it a second action with Fn, adjust RGB lighting and save local profiles. Settings go directly to the keyboard over USB. Keyloom needs no account or background service and never flashes firmware.

## Keyboard compatibility

**CSTM65 is the only model tested on physical hardware.** The eight experimental models have passed simulations using published layouts. We have not tested their USB connections, key changes, lighting or persistence on real keyboards.

| Drop keyboard | Keys | Hardware status |
| --- | ---: | --- |
| CSTM65 | 67 | Tested on hardware |
| CSTM80 | 88 | Experimental, untested on hardware |
| CTRL V1 | 87 | Experimental, untested on hardware |
| CTRL V2 | 87 | Experimental, untested on hardware |
| ALT V1 | 67 | Experimental, untested on hardware |
| ALT V2 | 67 | Experimental, untested on hardware |
| SHIFT V1 | 99 | Experimental, untested on hardware |
| SHIFT V2 | 99 | Experimental, untested on hardware |
| SENSE75 | 82 | Experimental, untested on hardware |

**Firmware matters.** The original CTRL, ALT and SHIFT (V1) and SENSE75 may need compatible XAP firmware before Keyloom can see them. See [Drop’s configuration guide](https://helpdesk.drop.com/hc/en-us/articles/44444057868305-How-to-Configure-your-Drop-Keyboard). Firmware that exposes only VIA, Vial or standard USB typing cannot be configured here.

Connect one XAP keyboard at a time. Keyloom expects 64-byte reports, a readable layout, a matching model and USB ID, supported remapping commands and an Esc unlock sequence. Unknown models and mismatched layouts stay read-only when readable. RGB changes require the firmware to support reading, setting and saving the RGB matrix. SENSE75 dial rotation is outside the editor’s scope.

**On an experimental model**, first check that the layout matches your keyboard and save a profile. Try one reversible change, refresh, then reconnect and check again. If anything looks wrong, stop and report the model and firmware version. Keyloom protects Esc, Fn and sensitive firmware actions. Original per-key defaults are available only for the recognized CSTM65 firmware. Use a saved profile to restore other models.

## Build and run

Use a Mac with macOS 14 or newer and recent Apple command line tools. The project uses SwiftUI, IOKit and the system zlib. There are no packages to download. Builds target the Mac's native architecture.

From the repository root, run

```sh
./build.sh test
./build.sh
open .build/Keyloom.app
```

The test suite simulates all nine models, including keymap edits, lighting, readback and rejected changes. To inspect a connected board without changing settings, run `./build.sh probe`. The app is locally ad hoc signed. To keep it, drag `.build/Keyloom.app` into Applications.

## Set up a shortcut

1. Connect the keyboard by USB and click **Refresh** if needed.
2. Click **K**, select **Fn + K**, then choose **Assign key → Media → Play/Pause**. K still types normally. Click the on-screen **Fn** key to see all Fn shortcuts.
3. Check the orange dots for pending edits. **Undo edit** returns to the saved assignment. On supported CSTM65 firmware, **Restore default** stages the original action for that key and layer.
4. Choose **Apply to keyboard**. For key changes, tap Esc on the physical keyboard within five seconds of the prompt. Keep the keyboard connected until verification finishes.

For shortcuts such as ⇧⌘S, assign S and select Shift and Command. **Inherit** uses the active layer below. Cyan dots mark customized assignments.

## Lighting and profiles

When RGB editing is available, use **Lighting → Solid** to pick a color, or choose an effect and adjust its speed and brightness. Some effects generate their own colors. The keyboard drawing previews the tint. Lighting applies to the whole keyboard.

**Profiles** saves the current draft as JSON or loads a compatible profile for review. Keyloom saves a local backup before writing changes. A disconnected cable can leave a partially applied keymap. If that happens, reconnect, refresh, then choose **Profiles → Load profile or backup**. Select a pre-change backup, review it and apply it.

Backups live in `~/Library/Application Support/Keyloom/Backups` and cover key assignments and RGB settings. Keep them private. The app does not record typing or send profiles anywhere.

## Contributing

Run the tests before proposing a change. For compatibility reports, include the model, firmware and macOS versions, steps to reproduce, and the expected and observed results. Omit serial numbers, personal paths, raw USB reports and profile files. Include whether a change survived unplugging and reconnecting the board. Please keep reports free of personal information.

Model checks use hardware definitions from [Drop’s XAP branch](https://github.com/Massdrop/qmk_firmware/tree/feature/riot_xap/keyboards/drop) and [QMK](https://github.com/qmk/qmk_firmware/tree/master/keyboards/drop). Keyloom is an independent project. It does not bundle firmware. See the [XAP protocol reference](https://github.com/Massdrop/qmk_firmware/blob/feature/riot_xap/docs/xap_0.3.0.md) for the commands the keyboard supports.

## License

[MIT](LICENSE)
