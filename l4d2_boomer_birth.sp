/**
 * L4D2 Boomer Birth
 *
 * When a female boomer (boomette) dies, spawn bot boomers ("minis").
 * Minis can be either gender; they are tracked per client and never split again.
 *
 * ConVars (saved in cfg/sourcemod/l4d2_boomer_birth.cfg):
 *   l4d2_boomer_birth_count   "3"    Minis per split, 0-10 (0 = disabled)
 *   l4d2_boomer_birth_health  "13"   Health given to each mini
 *   l4d2_boomer_birth_scale   "1.0"  Model scale for minis (1.0 = don't touch).
 *                                   EXPERIMENTAL: scaling player models in L4D2
 *                                   is unreliable and can break the boomer's model.
 *   l4d2_boomer_birth_debug   "0"    1 = print spawn/health info to the server console
 *
 * Requires: left4dhooks
 */

#include <sourcemod>
#include <sdktools>
#include <left4dhooks>

#pragma semicolon 1
#pragma newdecls required

#define TEAM_INFECTED 3
#define ZC_BOOMER     2

bool g_bMini[MAXPLAYERS + 1];

ConVar g_cvMiniCount;
ConVar g_cvMiniHealth;
ConVar g_cvMiniScale;
ConVar g_cvDebug;

public Plugin myinfo =
{
    name        = "L4D2 Boomer Birth",
    author      = "",
    description = "Female boomers split into mini boomers on death",
    version     = "0.5",
    url         = ""
};

public void OnPluginStart()
{
    g_cvMiniCount = CreateConVar("l4d2_boomer_birth_count", "3",
        "Number of mini boomers spawned when a female boomer dies (0 = disabled).",
        FCVAR_NOTIFY, true, 0.0, true, 10.0);
    g_cvMiniHealth = CreateConVar("l4d2_boomer_birth_health", "13",
        "Health given to each mini boomer.",
        FCVAR_NOTIFY, true, 1.0);
    g_cvMiniScale = CreateConVar("l4d2_boomer_birth_scale", "1.0",
        "Model scale for mini boomers (1.0 = leave unchanged). Experimental.",
        FCVAR_NOTIFY, true, 0.05, true, 2.0);
    g_cvDebug = CreateConVar("l4d2_boomer_birth_debug", "0",
        "1 = print mini boomer spawn and health info to the server console.",
        FCVAR_NONE, true, 0.0, true, 1.0);

    // Creates cfg/sourcemod/l4d2_boomer_birth.cfg on first load
    AutoExecConfig(true, "l4d2_boomer_birth");

    HookEvent("player_death", Event_PlayerDeath);
}

public void OnClientDisconnect(int client)
{
    g_bMini[client] = false;   // bot slots get reused, so never leave a stale flag
}

void DebugMsg(const char[] format, any ...)
{
    if (!g_cvDebug.BoolValue) return;
    char buffer[256];
    VFormat(buffer, sizeof(buffer), format, 2);
    PrintToServer("[BoomerBirth] %s", buffer);
}

bool IsBoomerBot(int client)
{
    return client > 0 && client <= MaxClients
        && IsClientInGame(client)
        && IsFakeClient(client)
        && GetClientTeam(client) == TEAM_INFECTED
        && GetEntProp(client, Prop_Send, "m_zombieClass") == ZC_BOOMER;
}

void Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    int victim = GetClientOfUserId(event.GetInt("userid"));
    if (victim <= 0 || !IsClientInGame(victim)) return;
    if (GetClientTeam(victim) != TEAM_INFECTED) return;
    if (GetEntProp(victim, Prop_Send, "m_zombieClass") != ZC_BOOMER) return;

    if (g_bMini[victim])       // a mini died: no children
    {
        g_bMini[victim] = false;
        DebugMsg("Mini %N died, no split.", victim);
        return;
    }

    // Only female boomers split
    char model[PLATFORM_MAX_PATH];
    GetClientModel(victim, model, sizeof(model));
    if (StrContains(model, "boomette", false) == -1) return;

    if (g_cvMiniCount.IntValue <= 0) return;

    float pos[3];
    GetClientAbsOrigin(victim, pos);

    DataPack dp;
    CreateDataTimer(0.2, Timer_SpawnMinis, dp, TIMER_FLAG_NO_MAPCHANGE);
    dp.WriteFloat(pos[0]);
    dp.WriteFloat(pos[1]);
    dp.WriteFloat(pos[2]);
}

Action Timer_SpawnMinis(Handle timer, DataPack dp)
{
    dp.Reset();
    float origin[3];
    origin[0] = dp.ReadFloat();
    origin[1] = dp.ReadFloat();
    origin[2] = dp.ReadFloat();

    int count = g_cvMiniCount.IntValue;
    if (count <= 0) return Plugin_Stop;
    float step = 360.0 / float(count);

    float ang[3];
    for (int i = 0; i < count; i++)
    {
        float pos[3];
        float rad = DegToRad(step * float(i));    // spread evenly in a circle so they don't overlap
        pos[0] = origin[0] + Cosine(rad) * 40.0;
        pos[1] = origin[1] + Sine(rad) * 40.0;
        pos[2] = origin[2] + 10.0;

        int mini = L4D2_SpawnSpecial(ZC_BOOMER, pos, ang);
        DebugMsg("L4D2_SpawnSpecial returned %d", mini);

        // Only touch the result if it really is a boomer bot
        if (!IsBoomerBot(mini))
        {
            DebugMsg("Index %d is not a boomer bot, skipping.", mini);
            continue;
        }

        g_bMini[mini] = true;

        // The game finishes setting up a new special infected after the spawn call
        // returns, so apply our changes a moment later or they get overwritten.
        CreateTimer(0.1, Timer_ApplyMini, GetClientUserId(mini), TIMER_FLAG_NO_MAPCHANGE);
    }
    return Plugin_Stop;
}

Action Timer_ApplyMini(Handle timer, int userid)
{
    int mini = GetClientOfUserId(userid);
    if (!IsBoomerBot(mini) || !g_bMini[mini] || !IsPlayerAlive(mini)) return Plugin_Stop;

    int before = GetClientHealth(mini);
    int hp = g_cvMiniHealth.IntValue;
    SetEntityHealth(mini, hp);

    float scale = g_cvMiniScale.FloatValue;
    if (scale != 1.0)
    {
        SetEntPropFloat(mini, Prop_Send, "m_flModelScale", scale);
    }

    DebugMsg("%N (client %d): health %d -> %d, scale %.2f",
        mini, mini, before, GetClientHealth(mini), scale);

    // Check again a second later to see if anything overrides our health
    if (g_cvDebug.BoolValue)
    {
        CreateTimer(1.0, Timer_DebugRecheck, userid, TIMER_FLAG_NO_MAPCHANGE);
    }
    return Plugin_Stop;
}

Action Timer_DebugRecheck(Handle timer, int userid)
{
    int mini = GetClientOfUserId(userid);
    if (mini > 0 && IsClientInGame(mini) && IsPlayerAlive(mini))
    {
        DebugMsg("%N (client %d): health 1s later = %d", mini, mini, GetClientHealth(mini));
    }
    return Plugin_Stop;
}
