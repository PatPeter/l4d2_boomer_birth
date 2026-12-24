# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

A single-file SourceMod plugin (`addons/sourcemod/scripting/l4d2_boomer_birth.sp`, laid out like the server's `addons/` tree) for a Left 4 Dead 2 dedicated server. When any boomer dies (male or female, bot or player), it gives birth to one randomly chosen outcome: either a horde of commons or a single special, shrunk with `m_flModelScale`. Depends on **left4dhooks** (`L4D2_SpawnSpecial`, `L4D2_SpawnWitch`).

## Build

```sh
./build.sh --no-push   # compile only, into addons/sourcemod/plugins/ (*.smx is gitignored)
./build.sh --no-reload # compile and install into the server's plugins/
./build.sh             # compile, install and reload on the live server
```

`build.sh` uses the SourceMod compiler and includes (including `left4dhooks.inc`) from the local L4D2 server at `~/left4dead2/left4dead2/addons/sourcemod`, which `SERVER_SM` overrides. It chooses `spcomp` or `spcomp64` to match `srcds_linux`; the server is currently 32-bit. A plain `./build.sh` installs into the live server and sends `sm plugins reload l4d2_boomer_birth` to its `left4dead2` screen session, so use `--no-push` just to check that it compiles.

Reload only works once the server has loaded the plugin; the first time it needs `sm plugins load l4d2_boomer_birth` or a map change.

There is no test suite. Testing happens in-game after `sm plugins reload l4d2_boomer_birth`: set `l4d2_boomer_birth_debug 1` to log each roll and spawn to the server console.

## How it works

- The outcomes live in the `Outcome` enum, with parallel arrays for each one's name, zombie class and default chance. Its chance cvar, `l4d2_boomer_birth_chance_<name>`, is created in a loop. To add an outcome, extend the enum and all three arrays. Only commons, the jockey and the witch are outcomes: they're the only ones confirmed in game to scale down properly. Tank, boomer, charger, spitter, smoker and hunter are deliberately left out (see below); don't add them back.
- `player_death` → if the victim is a boomer that wasn't itself born, the game type is allowed by the `l4d2_boomer_birth_gametypes` bitmask (`IsAllowedGameType`, using left4dhooks' `L4D_GetGameModeType`; 0 = all), and it's a boomette when `l4d2_boomer_birth_female_only` is 1, `RollOutcome` picks one outcome. Chances below a total of 100 leave room for "nothing"; above 100 they act as weights. A 0.2s `DataTimer` then carries the outcome and death position to `Timer_Birth`.
- After spawning, `Timer_Birth` announces the birth in chat, unless `l4d2_boomer_birth_announce` is 0: "The boomer birthed a <name> through his bussy." or "The boomette aborted a <name>!", with "<n> commons" in place of "a <name>" for commons. It uses `CHAT_TAG` and the same colour codes as `l4d2_kf_perks`. The spawn functions return whether anything spawned (a count for commons), so a failed spawn isn't announced. The boomette flag is read at death and carried in the `DataPack`. Outcome names are used as-is after "a", so a name starting with a vowel would need "an".
- Commons are created with `CreateEntityByName("infected")` on a 40-unit circle. The witch uses `L4D2_SpawnWitch` and specials use `L4D2_SpawnSpecial`.
- Scale (and, with `l4d2_boomer_birth_scale_health`, health × scale) is applied **0.1s after spawning**. The game finishes initializing a special infected after `L4D2_SpawnSpecial` returns, so a value set immediately gets overwritten. Always check the returned index with `IsInfectedBot` before modifying it.
- Born specials are tracked in `g_bBorn[client]` so they never give birth themselves. The flag is cleared on death and in `OnClientDisconnect`, because bot client slots get reused.
- Scaling works on commons, the jockey and the witch, which matches what `l4d_scale` (AlliedModders) does and was confirmed in game. Scaling a boomer or a spitter only scales its stomach, not its main model, a charger born from a boomer is immortal, a scaled smoker's legs aren't connected to its body (it also spawned with too much health), and the hunter doesn't scale properly either, so none of them is an outcome. Health is set through `SetEntityHealth` (specials) or `m_iHealth` (witch, commons). Don't write `m_iMaxHealth`: an earlier version did, and the spawns ended up with huge health.

## Conventions

- Bump `version` in `myinfo` with each change. Commit messages follow `vX.Y: <summary>`.
- When adding or changing a ConVar, update the header comment in the `.sp` file and the table in `README.md`. `AutoExecConfig` writes `cfg/sourcemod/l4d2_boomer_birth.cfg` only on first load, so an existing server config won't pick up new defaults.
