/**
 * Mini Boomer Split
 *
 * When a female boomer (boomette) dies, spawn bot boomers at 1/4 scale.
 * Minis can be either gender; they are tracked per client and never split again.
 *
 * ConVar (saved in cfg/sourcemod/mini_boomer_split.cfg):
 *   l4d2_mini_boomer_count  "3"  Minis per split, 0-10 (0 = disabled)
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
#define MINI_SCALE    0.25
#define MINI_HEALTH   13

bool g_bMini[MAXPLAYERS + 1];
ConVar g_cvMiniCount;

public Plugin myinfo =
{
    name        = "Mini Boomer Split",
    author      = "",
    description = "Female boomers split into 3 mini boomers on death",
    version     = "0.3",
    url         = ""
};

public void OnPluginStart()
{
    g_cvMiniCount = CreateConVar("l4d2_mini_boomer_count", "3",
        "Number of mini boomers spawned when a female boomer dies (0 = disabled).",
        FCVAR_NOTIFY, true, 0.0, true, 10.0);

    // Creates cfg/sourcemod/mini_boomer_split.cfg on first load
    AutoExecConfig(true, "mini_boomer_split");

    HookEvent("player_death", Event_PlayerDeath);
}

public void OnClientDisconnect(int client)
{
    g_bMini[client] = false;   // bot slots get reused, so never leave a stale flag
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
        if (mini <= 0) continue;                  // usually means no free client slot

        g_bMini[mini] = true;
        SetEntPropFloat(mini, Prop_Send, "m_flModelScale", MINI_SCALE);
        SetEntProp(mini, Prop_Data, "m_iMaxHealth", MINI_HEALTH);
        SetEntityHealth(mini, MINI_HEALTH);
    }
    return Plugin_Stop;
}
