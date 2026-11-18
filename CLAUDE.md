# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

A single-file SourceMod plugin (`addons/sourcemod/scripting/l4d2_boomer_birth.sp`, laid out like the server's `addons/` tree) for a Left 4 Dead 2 dedicated server. When a female boomer ("boomette") dies, it spawns bot boomers ("minis") around the death spot. Depends on **left4dhooks** (`L4D2_SpawnSpecial`).

## Build

```sh
./build.sh --no-push   # compile only, into addons/sourcemod/plugins/ (*.smx is gitignored)
./build.sh             # compile and install into the server's plugins/
```

`build.sh` uses the SourceMod compiler and includes (including `left4dhooks.inc`) from the local L4D2 server at `~/left4dead2/left4dead2/addons/sourcemod`, which `SERVER_SM` overrides. It chooses `spcomp` or `spcomp64` to match `srcds_linux`; the server is currently 32-bit. A plain `./build.sh` installs into the live server, so use `--no-push` just to check that it compiles.

There is no test suite. Testing happens in-game after `sm plugins reload l4d2_boomer_birth`: set `l4d2_boomer_birth_debug 1` to log spawn and health details to the server console.

## How it works

- `player_death` → if the victim is a boomette that isn't a mini, a 0.2s `DataTimer` carries the death position to `Timer_SpawnMinis`. That function spawns `l4d2_boomer_birth_count` boomers spaced evenly on a 40-unit circle.
- Minis are tracked in `g_bMini[client]`. A mini never splits again, whatever its gender. The flag is cleared on death and in `OnClientDisconnect`, because bot client slots get reused.
- Health and scale are applied in `Timer_ApplyMini`, **0.1s after spawning**. The game finishes initializing a special infected after `L4D2_SpawnSpecial` returns, so values set immediately get overwritten. Always check the returned index with `IsBoomerBot` before modifying it.
- Don't write `m_iMaxHealth`. Earlier versions did, and minis ended up with huge health.
- `m_flModelScale` (`l4d2_boomer_birth_scale`) is experimental and can distort the boomer model. The default of 1.0 leaves it unchanged.

## Conventions

- Bump `version` in `myinfo` with each change. Commit messages follow `vX.Y: <summary>`.
- When adding or changing a ConVar, update the header comment in the `.sp` file and the table in `README.md`. `AutoExecConfig` writes `cfg/sourcemod/l4d2_boomer_birth.cfg` only on first load, so an existing server config won't pick up new defaults.
