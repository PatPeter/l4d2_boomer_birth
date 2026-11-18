# L4D2 Boomer Birth

A SourceMod plugin for Left 4 Dead 2. When a female boomer dies, she splits into several mini boomers. Minis can be either gender, and they never split again.

## Requirements

- SourceMod
- [left4dhooks](https://forums.alliedmods.net/showthread.php?t=321696)

## Installation

1. Compile `l4d2_boomer_birth.sp` with `spcomp`.
2. Copy `l4d2_boomer_birth.smx` to `addons/sourcemod/plugins/`.
3. Restart the server or run `sm plugins load l4d2_boomer_birth`.

On first load, the plugin creates `cfg/sourcemod/l4d2_boomer_birth.cfg` with the default settings.

## ConVars

| ConVar | Default | Range | Description |
|---|---|---|---|
| `l4d2_boomer_birth_count` | `3` | 0 – 10 | How many mini boomers spawn when a female boomer dies. Set it to 0 to turn the plugin off. |
| `l4d2_boomer_birth_health` | `13` | ≥ 1 | Health of each mini boomer. |
| `l4d2_boomer_birth_scale` | `1.0` | 0.05 – 2.0 | Model scale for mini boomers. 1.0 keeps the normal size. Experimental: scaling can distort the boomer model. |
| `l4d2_boomer_birth_debug` | `0` | 0 – 1 | Set it to 1 to print each mini boomer's spawn and health info to the server console. |
