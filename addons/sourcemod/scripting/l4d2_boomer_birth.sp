/**
 * L4D2 Boomer Birth
 *
 * When any boomer dies (bot or player; optionally only female boomers), it
 * "gives birth" to ONE of:
 *   - a horde of little common infected, or
 *   - a single little jockey or witch.
 * Only the jockey, the witch and commons scale down properly (confirmed in
 * game), so they are the only outcomes.
 * Tanks, chargers, boomers, spitters and smokers are never born (see "Not born"
 * below).
 * Everything born is shrunk with m_flModelScale (default half size).
 * Each birth is announced in chat (l4d2_boomer_birth_announce), e.g. "The boomer birthed a jockey through
 * his bussy." or
 * "The boomette aborted 6 commons!".
 *
 * Each outcome, and "nothing", has a percent chance. They don't have to add up
 * to 100: if they add up to less, the remainder is also nothing; if they add up
 * to more, they are treated as relative weights. Babies never give birth
 * themselves.
 *
 * ConVars (saved in cfg/sourcemod/l4d2_boomer_birth.cfg):
 *   l4d2_boomer_birth_scale           "0.5"   Model scale for everything born
 *   l4d2_boomer_birth_scale_health    "1"     1 = health is multiplied by the scale too
 *   l4d2_boomer_birth_chance_common   "50"    % chance of a horde of commons
 *   l4d2_boomer_birth_common_min      "5"     Fewest commons in a horde
 *   l4d2_boomer_birth_common_max      "30"    Most commons in a horde (30 is the
 *                                             director's z_mob_spawn_max_size default)
 *   l4d2_boomer_birth_chance_jockey   "30"    % chance of a jockey
 *   l4d2_boomer_birth_chance_witch    "10"    % chance of a witch
 *   l4d2_boomer_birth_chance_nothing  "10"    % chance nothing is born
 *   l4d2_boomer_birth_female_only     "0"     1 = only female boomers give birth
 *   l4d2_boomer_birth_gametypes       "0"     Game types the plugin runs in. 0 = all,
 *                                             otherwise add up: 1 coop (incl. realism),
 *                                             2 versus, 4 survival, 8 scavenge
 *   l4d2_boomer_birth_announce        "1"     1 = announce each birth in chat
 *   l4d2_boomer_birth_debug           "0"     1 = print births to the server console
 *
 * Not born (deliberately left out of the outcomes and ConVars):
 *   - Tank.
 *   - Boomer: m_flModelScale only scales the boomer's stomach, not its main
 *     model.
 *   - Charger: a charger born from a boomer is immortal.
 *   - Spitter: like the boomer, m_flModelScale only scales the spitter's
 *     stomach, not its main model.
 *   - Smoker: a scaled smoker's legs aren't connected to its body, and it
 *     spawns with too much health.
 *   - Hunter: doesn't scale down properly (confirmed in game).
 *
 * Requires: left4dhooks
 */

#include <sourcemod>
#include <sdktools>
#include <left4dhooks>

#pragma semicolon 1
#pragma newdecls required

#define TEAM_INFECTED 3

// Same colour scheme as l4d2_kf_perks: \x04 green, \x05 olive, \x01 default
#define CHAT_TAG "\x04[Boomer Birth]\x01"

#define ZC_BOOMER  2
#define ZC_JOCKEY  5

// Possible outcomes of a birth. Order is the order the roll walks through.
// Only commons, the jockey and the witch scale down properly (confirmed in game).
// No tank, boomer, charger, spitter, smoker or hunter: scaling a boomer or spitter
// only shrinks its stomach, a charger born this way is immortal, a scaled smoker's
// legs come apart from its body, and a hunter doesn't scale properly either.
enum Outcome
{
    Outcome_Common = 0,
    Outcome_Jockey,
    Outcome_Witch,
    Outcome_Count
}

static const char g_sOutcomeName[Outcome_Count][] =
{
    "common", "jockey", "witch"
};

// zombieClass for outcomes spawned with L4D2_SpawnSpecial (0 = not a special)
static const int g_iOutcomeClass[Outcome_Count] =
{
    0, ZC_JOCKEY, 0
};

static const char g_sChanceDefault[Outcome_Count][] =
{
    "50", "30", "10"
};

// Specials this plugin spawned; they never give birth
bool g_bBorn[MAXPLAYERS + 1];

ConVar g_cvChance[Outcome_Count];
ConVar g_cvChanceNothing;
ConVar g_cvScale;
ConVar g_cvScaleHealth;
ConVar g_cvCommonMin;
ConVar g_cvCommonMax;
ConVar g_cvFemaleOnly;
ConVar g_cvGameTypes;
ConVar g_cvAnnounce;
ConVar g_cvDebug;

public Plugin myinfo =
{
    name        = "L4D2 Boomer Birth",
    author      = "",
    description = "Boomers give birth to little infected on death",
    version     = "1.5",
    url         = ""
};

public void OnPluginStart()
{
    g_cvScale = CreateConVar("l4d2_boomer_birth_scale", "0.5",
        "Model scale for everything a boomer gives birth to (1.0 = normal size).",
        FCVAR_NOTIFY, true, 0.05, true, 2.0);
    g_cvScaleHealth = CreateConVar("l4d2_boomer_birth_scale_health", "1",
        "1 = multiply the health of everything born by l4d2_boomer_birth_scale, 0 = keep normal health.",
        FCVAR_NOTIFY, true, 0.0, true, 1.0);

    char name[64], desc[128];
    for (int i = 0; i < view_as<int>(Outcome_Count); i++)
    {
        FormatEx(name, sizeof(name), "l4d2_boomer_birth_chance_%s", g_sOutcomeName[i]);
        if (view_as<Outcome>(i) == Outcome_Common)
            strcopy(desc, sizeof(desc), "Percent chance a dead boomer births a horde of little common infected.");
        else
            FormatEx(desc, sizeof(desc), "Percent chance a dead boomer births a little %s.", g_sOutcomeName[i]);
        g_cvChance[i] = CreateConVar(name, g_sChanceDefault[i], desc, FCVAR_NOTIFY, true, 0.0, true, 100.0);
    }
    g_cvChanceNothing = CreateConVar("l4d2_boomer_birth_chance_nothing", "10",
        "Percent chance a dead boomer births nothing. Chances don't need to add up to 100.",
        FCVAR_NOTIFY, true, 0.0, true, 100.0);

    g_cvCommonMin = CreateConVar("l4d2_boomer_birth_common_min", "5",
        "Fewest common infected in a birthed horde.",
        FCVAR_NOTIFY, true, 1.0, true, 30.0);
    g_cvCommonMax = CreateConVar("l4d2_boomer_birth_common_max", "30",
        "Most common infected in a birthed horde (30 = a full AI director mob).",
        FCVAR_NOTIFY, true, 1.0, true, 30.0);
    g_cvGameTypes = CreateConVar("l4d2_boomer_birth_gametypes", "0",
        "Game types to run in. 0 = all. Otherwise add up: 1 = coop (incl. realism), 2 = versus, 4 = survival, 8 = scavenge.",
        FCVAR_NOTIFY, true, 0.0, true, 15.0);
    g_cvFemaleOnly = CreateConVar("l4d2_boomer_birth_female_only", "0",
        "1 = only female boomers give birth, 0 = all boomers do.",
        FCVAR_NOTIFY, true, 0.0, true, 1.0);
    g_cvAnnounce = CreateConVar("l4d2_boomer_birth_announce", "1",
        "1 = announce each birth in chat, 0 = stay quiet.",
        FCVAR_NOTIFY, true, 0.0, true, 1.0);
    g_cvDebug = CreateConVar("l4d2_boomer_birth_debug", "0",
        "1 = print what each boomer gives birth to in the server console.",
        FCVAR_NONE, true, 0.0, true, 1.0);

    // Creates cfg/sourcemod/l4d2_boomer_birth.cfg on first load
    AutoExecConfig(true, "l4d2_boomer_birth");

    HookEvent("player_death", Event_PlayerDeath);
}

public void OnClientDisconnect(int client)
{
    g_bBorn[client] = false;   // bot slots get reused, so never leave a stale flag
}

void DebugMsg(const char[] format, any ...)
{
    if (!g_cvDebug.BoolValue) return;
    char buffer[256];
    VFormat(buffer, sizeof(buffer), format, 2);
    PrintToServer("[BoomerBirth] %s", buffer);
}

void Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    int victim = GetClientOfUserId(event.GetInt("userid"));
    if (victim <= 0 || !IsClientInGame(victim)) return;
    if (GetClientTeam(victim) != TEAM_INFECTED) return;

    if (g_bBorn[victim])       // a baby died: no birth
    {
        g_bBorn[victim] = false;
        return;
    }

    // Every boomer gives birth, bot or player; optionally only female ones
    if (GetEntProp(victim, Prop_Send, "m_zombieClass") != ZC_BOOMER) return;

    if (!IsAllowedGameType())
    {
        DebugMsg("%N died, but this game type (%d) is disabled.", victim, L4D_GetGameModeType());
        return;
    }

    bool female = IsBoomette(victim);
    if (g_cvFemaleOnly.BoolValue && !female) return;

    Outcome outcome = RollOutcome();
    if (outcome == Outcome_Count)
    {
        DebugMsg("%N died, rolled nothing.", victim);
        return;
    }
    DebugMsg("%N died, rolled %s.", victim, g_sOutcomeName[outcome]);

    float pos[3];
    GetClientAbsOrigin(victim, pos);

    DataPack dp;
    CreateDataTimer(0.2, Timer_Birth, dp, TIMER_FLAG_NO_MAPCHANGE);
    dp.WriteCell(outcome);
    dp.WriteCell(female);
    dp.WriteFloat(pos[0]);
    dp.WriteFloat(pos[1]);
    dp.WriteFloat(pos[2]);
}

/**
 * Picks one outcome using the chance ConVars. Returns Outcome_Count for "nothing".
 */
Outcome RollOutcome()
{
    float total = 0.0;
    for (int i = 0; i < view_as<int>(Outcome_Count); i++)
        total += g_cvChance[i].FloatValue;
    if (total <= 0.0) return Outcome_Count;
    total += g_cvChanceNothing.FloatValue;

    // "Nothing" takes up the end of the range, after every outcome: below 100
    // the leftover is also nothing; above 100 all chances act as weights.
    float roll = GetRandomFloat(0.0, total > 100.0 ? total : 100.0);
    for (int i = 0; i < view_as<int>(Outcome_Count); i++)
    {
        float chance = g_cvChance[i].FloatValue;
        if (chance > 0.0 && roll < chance) return view_as<Outcome>(i);
        roll -= chance;
    }
    return Outcome_Count;
}

Action Timer_Birth(Handle timer, DataPack dp)
{
    dp.Reset();
    Outcome outcome = dp.ReadCell();
    bool female = dp.ReadCell();
    float origin[3];
    origin[0] = dp.ReadFloat();
    origin[1] = dp.ReadFloat();
    origin[2] = dp.ReadFloat() + 10.0;

    switch (outcome)
    {
        case Outcome_Common:
        {
            int count = SpawnCommonHorde(origin);
            if (count > 0) AnnounceCommons(female, count);
        }
        case Outcome_Witch:
        {
            if (SpawnLittleWitch(origin)) AnnounceSpecial(female, outcome);
        }
        default:
        {
            if (SpawnLittleSpecial(g_iOutcomeClass[outcome], origin)) AnnounceSpecial(female, outcome);
        }
    }
    return Plugin_Stop;
}

/**
 * True if l4d2_boomer_birth_gametypes allows the current game type.
 * Uses left4dhooks' base type (GAMEMODE_COOP/VERSUS/SURVIVAL/SCAVENGE), so
 * realism and mutations count as the type they're built on.
 */
bool IsAllowedGameType()
{
    int allowed = g_cvGameTypes.IntValue;
    if (allowed == 0) return true;
    return (L4D_GetGameModeType() & allowed) != 0;
}

bool IsBoomette(int client)
{
    char model[PLATFORM_MAX_PATH];
    GetClientModel(client, model, sizeof(model));
    return StrContains(model, "boomette", false) != -1;
}

// "The boomer birthed a jockey through his bussy." / "The boomette aborted a jockey!"
void AnnounceSpecial(bool female, Outcome outcome)
{
    if (!g_cvAnnounce.BoolValue) return;
    if (female)
        PrintToChatAll("%s The boomette aborted a \x05%s\x01!", CHAT_TAG, g_sOutcomeName[outcome]);
    else
        PrintToChatAll("%s The boomer birthed a \x05%s\x01 through his bussy.", CHAT_TAG, g_sOutcomeName[outcome]);
}

// "The boomer birthed 6 commons through his bussy." / "The boomette aborted 6 commons!"
void AnnounceCommons(bool female, int count)
{
    if (!g_cvAnnounce.BoolValue) return;
    char noun[16];
    strcopy(noun, sizeof(noun), count == 1 ? "common" : "commons");
    if (female)
        PrintToChatAll("%s The boomette aborted \x04%d\x01 \x05%s\x01!", CHAT_TAG, count, noun);
    else
        PrintToChatAll("%s The boomer birthed \x04%d\x01 \x05%s\x01 through his bussy.", CHAT_TAG, count, noun);
}

/**
 * Returns how many commons were actually created.
 */
int SpawnCommonHorde(const float origin[3])
{
    int min = g_cvCommonMin.IntValue;
    int max = g_cvCommonMax.IntValue;
    if (max < min) max = min;
    int count = GetRandomInt(min, max);

    int spawned = 0;
    float step = 360.0 / float(count);
    for (int i = 0; i < count; i++)
    {
        float pos[3];
        float rad = DegToRad(step * float(i));    // spread evenly in a circle so they don't overlap
        pos[0] = origin[0] + Cosine(rad) * 40.0;
        pos[1] = origin[1] + Sine(rad) * 40.0;
        pos[2] = origin[2];

        int common = CreateEntityByName("infected");
        if (common == -1)
        {
            DebugMsg("Could not create common infected.");
            continue;
        }
        TeleportEntity(common, pos, NULL_VECTOR, NULL_VECTOR);
        DispatchSpawn(common);
        ActivateEntity(common);
        CreateTimer(0.1, Timer_ScaleEntity, EntIndexToEntRef(common), TIMER_FLAG_NO_MAPCHANGE);
        spawned++;
    }
    DebugMsg("Spawned %d of %d commons.", spawned, count);
    return spawned;
}

bool SpawnLittleWitch(const float origin[3])
{
    float ang[3];
    ang[1] = GetRandomFloat(0.0, 360.0);
    int witch = L4D2_SpawnWitch(origin, ang);
    DebugMsg("L4D2_SpawnWitch returned %d", witch);
    if (witch <= MaxClients || !IsValidEntity(witch)) return false;

    CreateTimer(0.1, Timer_ScaleEntity, EntIndexToEntRef(witch), TIMER_FLAG_NO_MAPCHANGE);
    return true;
}

bool SpawnLittleSpecial(int zombieClass, const float origin[3])
{
    float ang[3];
    int special = L4D2_SpawnSpecial(zombieClass, origin, ang);
    DebugMsg("L4D2_SpawnSpecial(%d) returned %d", zombieClass, special);

    // Only touch the result if it really is the infected bot we asked for
    if (!IsInfectedBot(special, zombieClass))
    {
        DebugMsg("Index %d is not a class %d bot, skipping.", special, zombieClass);
        return false;
    }

    g_bBorn[special] = true;

    // The game finishes setting up a new special infected after the spawn call
    // returns, so apply the scale a moment later or it gets overwritten.
    CreateTimer(0.1, Timer_ScaleSpecial, GetClientUserId(special), TIMER_FLAG_NO_MAPCHANGE);
    return true;
}

bool IsInfectedBot(int client, int zombieClass)
{
    return client > 0 && client <= MaxClients
        && IsClientInGame(client)
        && IsFakeClient(client)
        && GetClientTeam(client) == TEAM_INFECTED
        && GetEntProp(client, Prop_Send, "m_zombieClass") == zombieClass;
}

Action Timer_ScaleSpecial(Handle timer, int userid)
{
    int special = GetClientOfUserId(userid);
    if (special <= 0 || !g_bBorn[special] || !IsClientInGame(special) || !IsPlayerAlive(special))
        return Plugin_Stop;

    float scale = g_cvScale.FloatValue;
    SetEntPropFloat(special, Prop_Send, "m_flModelScale", scale);

    // Health is set at the same point as the scale, after the game has
    // finished its own setup. Don't touch m_iMaxHealth (it gave huge health).
    int before = GetClientHealth(special);
    if (g_cvScaleHealth.BoolValue)
        SetEntityHealth(special, ScaledHealth(before, scale));

    DebugMsg("%N (client %d): scale %.2f, spawned with %d HP (normal %d)",
        special, special, scale, GetClientHealth(special), before);
    return Plugin_Stop;
}

Action Timer_ScaleEntity(Handle timer, int ref)
{
    int entity = EntRefToEntIndex(ref);
    if (entity == INVALID_ENT_REFERENCE) return Plugin_Stop;

    float scale = g_cvScale.FloatValue;
    SetEntPropFloat(entity, Prop_Send, "m_flModelScale", scale);

    int before = GetEntProp(entity, Prop_Data, "m_iHealth");
    if (g_cvScaleHealth.BoolValue)
        SetEntProp(entity, Prop_Data, "m_iHealth", ScaledHealth(before, scale));

    char classname[32];
    GetEntityClassname(entity, classname, sizeof(classname));
    DebugMsg("%s (entity %d): scale %.2f, spawned with %d HP (normal %d)",
        classname, entity, scale, GetEntProp(entity, Prop_Data, "m_iHealth"), before);
    return Plugin_Stop;
}

int ScaledHealth(int health, float scale)
{
    int hp = RoundToCeil(float(health) * scale);
    return hp < 1 ? 1 : hp;
}
