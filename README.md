# L4D2 Boomer Birth

A SourceMod plugin for Left 4 Dead 2. When any boomer dies (bot or player, male or female unless `l4d2_boomer_birth_female_only` is 1), it gives birth to either a horde of little common infected or one little special infected. Everything it births is shrunk to half size by default, and its health is scaled by the same amount. It never births a tank, and whatever it births never gives birth itself.


Every birth is announced in chat, in the same style as the Killing Floor perks plugin. Set `l4d2_boomer_birth_announce` to 0 to turn this off.

- **Boomer:** "The boomer birthed a jockey through his bussy." or "The boomer birthed 6 commons through his bussy."
- **Boomette:** "The boomette aborted a jockey!" or "The boomette aborted 5 commons!"

Nothing is announced when a death births nothing or the spawn fails.

Each possible birth has its own percent chance, and so does nothing being born (`l4d2_boomer_birth_chance_nothing`). The plugin picks one per death. The chances don't have to add up to 100:

- If they add up to less than 100, the rest is also the chance that nothing is born. With the defaults (50 commons, 30 jockey, 10 witch, 10 nothing) they add up to exactly 100, so 10% of deaths birth nothing.
- If they add up to more than 100, they act as relative weights. For example, 60/30/10 with 25 nothing gives nothing 25 out of 125, or 20%.
- Setting every birth chance to 0 turns the plugin off.

## Requirements

- SourceMod
- [left4dhooks](https://forums.alliedmods.net/showthread.php?t=321696)

## Installation

1. Run `./build.sh` to compile the plugin and copy `l4d2_boomer_birth.smx` into the server's `addons/sourcemod/plugins/`. It uses `~/left4dead2/left4dead2/addons/sourcemod` unless you set `SERVER_SM=/path/to/addons/sourcemod`. Use `./build.sh --no-push` to compile into this project's `addons/sourcemod/plugins/` without installing.
2. The first time, run `sm plugins load l4d2_boomer_birth` or change map. After that, `./build.sh` reloads the plugin itself (`--no-reload` skips that).

On first load, the plugin creates `cfg/sourcemod/l4d2_boomer_birth.cfg` with the default settings.

## ConVars

| ConVar | Default | Range | Description |
|---|---|---|---|
| `l4d2_boomer_birth_scale` | `0.5` | 0.05 – 2.0 | Model scale for everything born. 1.0 is normal size. |
| `l4d2_boomer_birth_scale_health` | `1` | 0 – 1 | Set it to 1 to multiply the health of everything born by the scale, so at 0.5 a jockey has half its normal health. At 0, health is left at the game default. |
| `l4d2_boomer_birth_chance_common` | `50` | 0 – 100 | Percent chance of a horde of common infected. |
| `l4d2_boomer_birth_common_min` | `5` | 1 – 30 | Fewest common infected in a horde. |
| `l4d2_boomer_birth_common_max` | `30` | 1 – 30 | Most common infected in a horde. The default of 30 matches a full AI Director mob (`z_mob_spawn_max_size`). |
| `l4d2_boomer_birth_chance_jockey` | `30` | 0 – 100 | Percent chance of a jockey. |
| `l4d2_boomer_birth_chance_witch` | `10` | 0 – 100 | Percent chance of a witch. |
| `l4d2_boomer_birth_chance_nothing` | `10` | 0 – 100 | Percent chance nothing is born. Works as a weight like the others when the chances add up to more than 100. |
| `l4d2_boomer_birth_female_only` | `0` | 0 – 1 | Set it to 1 so only female boomers give birth. At 0, all boomers do. |
| `l4d2_boomer_birth_gametypes` | `0` | 0 – 15 | Game types the plugin runs in. 0 means all of them. Otherwise add up the ones you want: 1 = coop (including realism), 2 = versus, 4 = survival, 8 = scavenge. For example, 3 is coop and versus only. Mutations count as the game type they're built on. |
| `l4d2_boomer_birth_announce` | `1` | 0 – 1 | Set it to 1 to announce each birth in chat. At 0, births are silent. |
| `l4d2_boomer_birth_debug` | `0` | 0 – 1 | Set it to 1 to print each birth to the server console, including the scale and HP each spawn starts with. |

## Infected that are never born

Only the jockey, the witch and common infected scale down properly, which was confirmed in game. Everything else can't be born at all: it has no chance cvar and isn't in the roll.

- **Tank.**
- **Boomer:** setting `m_flModelScale` on a boomer only scales its stomach, not its main model.
- **Charger:** a charger born from a boomer is immortal.
- **Spitter:** like the boomer, scaling only shrinks its stomach, not its main model.
- **Smoker:** a scaled smoker's legs aren't connected to its body, and it spawns with too much health.
- **Hunter:** doesn't scale down properly.
