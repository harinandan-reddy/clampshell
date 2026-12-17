# clampshell

Keep an external display's link in a mode it can actually hold.

On Apple silicon Macs, macOS picks the colour mode (bit depth, pixel encoding,
range, HDR transfer function) for an external display by itself. It ranks the
modes by a score and takes the highest, and 12-bit modes always score highest.
When the cable, adapter or display cannot carry that mode, the result is
"No Signal", and macOS picks the same mode again after every reconnect, lid
close or wake.

clampshell watches external displays and holds them to rules you set, such as
"never more than 10-bit above 100 Hz" or "never above 120 Hz". It works with
any external display. It needs no root access, no SIP changes and no paid app.

## Status

Early. Only the read-only `status` command exists so far.

| Command | State | What it does |
|---|---|---|
| `status` | Done | Shows each external display's live timing and colour mode, and every colour mode the current timing allows, with macOS's score for each |
| `apply` | Planned | Applies the rules once |
| `watch` | Planned | Runs in the background and re-applies the rules after every reconnect |
| `reset` | Planned | Resets a Synaptics VMM7100 DisplayPort-to-HDMI converter over USB |

## Build and run

Requires macOS 14 or later on Apple silicon and the Xcode command line tools.

```sh
swift build -c release
.build/release/clampshell status
```

Example output for a TV behind a USB-C to HDMI 2.1 converter:

```
== LG TV SSCR2
   live timing: #93 (digital-out 10093) 3840x2160 @ 120.00 Hz
   live colour: #147 (digital-out 10147) 10-bit RGB Full HDR10 (PQ)
   colour modes allowed at this timing:
     #147 10-bit RGB Full HDR10 (PQ) score 447999  <- current
     #151 12-bit RGB Full HDR10 (PQ) score 647999
     ...
```

## Planned rules (generic, per display)

```json
{
  "pollSeconds": 3,
  "displays": [
    {
      "match": { "nameContains": "LG TV" },
      "maxRefreshHz": 120,
      "maxDepth": 10,
      "maxDepthAboveHz": 100,
      "prefer": { "encoding": "RGB", "range": "Full" },
      "linkWatch": { "downSeconds": 10, "resetVMM7100": true }
    }
  ]
}
```

Leaving out `match` applies the rule to every external display.

## How it works

- The live mode is read with the private
  `IOMobileFramebufferGetDigitalOutMode` call and set with
  `IOMobileFramebufferSetDigitalOutMode`. Both are loaded at runtime with
  `dlopen`, so a future macOS that removes them produces an error, not a crash
  at launch.
- The available modes come from the IORegistry: each
  `IOMobileFramebufferShim` node has `TimingElements`, and each timing has a
  `ColorModes` list.
- The digital-out IDs are the registry element IDs plus 10000. This was
  observed on macOS 27.3 and is consistent with IDs published by DisplayFixer.
- Registry `EOTF` values: 0 is SDR and 2 is PQ (HDR10). Value 3 also appears and
  is not yet identified.

## Safety rules for `apply` and `watch`

Setting a colour mode that the display is not currently offering has
kernel-panicked at least one Mac (reported by DisplayFixer). So clampshell will:

1. only choose a colour mode from the current timing's live `ColorModes` list,
   re-read immediately before every set;
2. never choose a mode listed in the timing's `UnsafeColorElementIDs`;
3. never act while the display is asleep or mid-reconnect;
4. read the live mode back after every set, and back off after a failure.

## Credits

The private API usage builds on open-source work that documented it:

- [olekovin/mac-rgb-lock](https://github.com/olekovin/mac-rgb-lock) and
  [nachmore/mac-display](https://github.com/nachmore/mac-display): digital-out
  mode get and set
- [Vextil/DisplayFixer](https://github.com/Vextil/DisplayFixer): research on
  mode IDs, link data and the panic risk
- [FisiFla/FBD](https://github.com/FisiFla/FBD): DPCD reads over AUX
- [waydabber/vmm7100reset](https://github.com/waydabber/vmm7100reset): VMM7100
  reset over USB HID

## Disclaimer

This tool calls undocumented Apple APIs. A macOS update can change or remove
them. Use at your own risk.
