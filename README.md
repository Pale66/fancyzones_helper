# FancyZones Helper

An AutoHotkey v2 script for navigating between windows assigned to [PowerToys FancyZones](https://learn.microsoft.com/windows/powertoys/fancyzones) zones and moving windows between them using simple hotkeys.

## Requirements

- AutoHotkey v2
- Microsoft PowerToys with FancyZones enabled

The script uses a third-party JSON parsing library included in the repository.

## Configuration

Hotkeys and zone mappings are configured at the bottom of `fancyzones_helper.ahk`.

```
Hotkeys := {
    SelectKey: "Control",
    MoveKey: "LAlt",
}
```

`SelectKey` moves the cursor to the center of the selected zone and activates the window under it.

`MoveKey` moves the currently active window to the selected zone.

Both actions move the mouse cursor to the center of the target zone.

Avoid using **Shift** or **Ctrl** as `MoveKey`, as they conflict with FancyZones behavior. **Ctrl** can be held together with the move hotkey to use FancyZones' multi-zone spanning behavior.

### Zone mapping

Zones are assigned to keys through `ZonesMapping`:

```
ZonesMapping["1"] := [1, 1]
ZonesMapping["2"] := [1, 2]
ZonesMapping["3"] := [2, 1]
```

The format is:

```
ZonesMapping["key"] := [monitor, zone]
```

For example, `[2, 1]` means zone 1 on monitor 2.

With the configuration above:

```
Ctrl + 3  → select the window in monitor 2, zone 1
LAlt + 3  → move the active window to monitor 2, zone 1
```

## Layout support

Only **custom Grid layouts** are supported.

Default FancyZones layouts can still be used by copying them in the FancyZones editor, which converts the copy into a custom layout.

FancyZones configuration is read when the script starts. Restart the script after applying a new layout or changing FancyZones settings.
