<p align="center">
  <img src="assets/banner.png" alt="TV Night-Shift: a Mac with Night Shift on, connected by cable to a TV showing the same warm tint" width="720">
</p>

<h1 align="center">tv-nightshift</h1>

<p align="center"><b>Mirror macOS Night Shift onto your TV or external display.</b></p>

macOS Night Shift warms the colors of the built-in display at night. On many external screens, especially **TVs**, it has no effect. macOS flags them as televisions, and the Night Shift option does not appear for them in *System Settings → Displays*.

`tv-nightshift` is a small background agent that closes that gap. It watches the system Night Shift state and applies a matching warm color filter to every external display:

- **Night Shift on** → the TV turns warm.
- **Night Shift off** → the TV goes back to normal colors.
- **Intensity slider** → the TV follows it, from 6500 K (neutral) to about 2700 K (maximum warmth).
- **Schedule** (sunset to sunrise, or custom) → followed automatically, since it reads the system state.

The TV needs no configuration, pairing or app.

---

## How it works

```
 ┌──────────────────────┐      poll every 2 s      ┌───────────────────────────┐
 │ CoreBrightness       │ ───────────────────────▶ │ tv-nightshift (agent)     │
 │ (Night Shift state + │                          │  strength → Kelvin → RGB  │
 │  strength)           │                          └─────────────┬─────────────┘
 └──────────────────────┘                                        │ CGSetDisplayTransferByTable
                                                                 ▼
                                           ┌──────────────────────────────────────┐
                                           │ External displays (TV, monitors)     │
                                           │ gamma table: R × 1.00, G × 0.86 …    │
                                           └──────────────────────────────────────┘
```

1. **Reads Night Shift** through `CBBlueLightClient`, a class in Apple's private `CoreBrightness` framework. That is the same source the Control Center uses. It gets whether Night Shift is enabled and its strength (0–1).
2. **Converts strength to a color temperature**: `kelvin = 6500 − strength × 3800`. It turns that into RGB multipliers with Tanner Helland's blackbody approximation, normalized to 6500 K.
3. **Applies a gamma table** to every **non-built-in** display with `CGSetDisplayTransferByTable` (public CoreGraphics API). The built-in display is left alone, since macOS already handles it.
4. **Keeps it in sync** by polling every 2 seconds. It re-applies the table only when the one on the display differs from the expected one. That also covers macOS resetting it after a cable re-plug, resolution change or wake from sleep.

> A gamma table lives only as long as the process that set it. That is why `tv-nightshift` runs as a `LaunchAgent` with `KeepAlive`. If the agent stops, the TV reverts to neutral colors.

---

## Compatibility

### Tested

| Component | Version |
|---|---|
| Mac | Apple Silicon (M5), arm64 |
| macOS | 26.7 |
| Display | Samsung Crystal UHD 4K TV (2023, Tizen), connected over HDMI |

### Expected to work

The tool relies on two things: Night Shift itself and gamma tables on the external display.

| | Requirement |
|---|---|
| **Mac** | Any Mac that supports Night Shift (2012 or later), Apple Silicon or Intel. `install.sh` compiles for the local architecture. |
| **macOS** | 10.12.4 (Sierra) or later, the release that introduced Night Shift. Only macOS 26 has actually been tested. |
| **Displays** | TVs and monitors wired directly over **HDMI, DisplayPort, USB-C / Thunderbolt**, including through passive adapters and docks that pass the video signal through natively. Any TV brand (Samsung, LG, Sony, TCL, …), projectors and regular monitors. |

### Not supported

| Setup | Why |
|---|---|
| **AirPlay** to a TV or Apple TV | The stream is encoded by macOS. Gamma tables are not applied to AirPlay targets. |
| **Sidecar** (iPad as display) | Same: it is a virtual display. |
| **DisplayLink** USB adapters / docks | DisplayLink drivers create virtual displays that usually ignore gamma tables. |
| **Apps running on the TV itself** (Netflix, YouTube, Tizen / webOS / Google TV apps) | The filter changes only the video signal the Mac sends. When the TV shows its own content, nothing changes. Use the TV's own eye-comfort or color-temperature setting for that. |

> **Note on private APIs**: reading the Night Shift state uses `CoreBrightness`, which is not a public framework. Apple could change it in a future macOS release. If that happens, `tv-nightshift status` will report wrong values. Applying the filter uses only public CoreGraphics APIs.

---

## Installation

Requirements: Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/leonardograndi/tv-nightshift.git
cd tv-nightshift
./install.sh
```

`install.sh` does three things:

1. Compiles `tv-nightshift.m` to `~/.local/bin/tv-nightshift`.
2. Creates `~/Library/LaunchAgents/local.tv-nightshift.plist` (runs at login, restarted if it exits).
3. Loads the agent right away.

To remove everything:

```bash
./uninstall.sh
```

## Usage

After installing, nothing else is needed. Toggle Night Shift as usual:

- **Control Center → Display → Night Shift**, or
- **System Settings → Displays → Night Shift…**

The TV follows within 2 seconds.

### CLI

```bash
tv-nightshift status   # Night Shift state, strength, Kelvin and the RGB applied to each external display
tv-nightshift on       # turn system Night Shift on
tv-nightshift off      # turn system Night Shift off
tv-nightshift selftest # check the color math
tv-nightshift          # run the agent in the foreground (what launchd runs)
```

Example:

```
$ tv-nightshift status
Night Shift: enabled=1 active=1 strength=0.50 (~4600K)
external display 2: RGB 1.00/0.86/0.77 (ok)
```

### Logs

```bash
tail -f /tmp/tv-nightshift.log
```

Every change of state is logged:

```
display 2: Night Shift on (strength 0.50) -> RGB 1.00/0.86/0.77
display 2: Night Shift off (strength 0.50) -> RGB 1.00/1.00/1.00
```

---

## Troubleshooting

| Symptom | Check |
|---|---|
| TV does not change color | `launchctl print gui/$(id -u)/local.tv-nightshift` should show `state = running`. Then run `tv-nightshift status`. |
| `status` shows the right RGB but the TV looks the same | The connection probably does not honor gamma tables (AirPlay, DisplayLink, some docks). Try a direct HDMI / USB-C cable. |
| Colors look wrong after unplugging | Run `./uninstall.sh`, or log out and back in. macOS resets gamma tables when the agent stops. |
| Conflicts with f.lux, Lunar, BetterDisplay, etc. | Those tools also write gamma tables. Only one of them should control external displays. |

---

## Project layout

```
tv-nightshift.m   # the agent and CLI (Objective-C, ~120 lines)
install.sh        # build + LaunchAgent install
uninstall.sh      # removal
assets/banner.png # README image
```

## License

[MIT](LICENSE): free to use, modify and redistribute.
