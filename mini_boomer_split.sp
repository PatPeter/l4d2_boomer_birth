#include <sourcemod>
#include <sdktools>
#include <left4dhooks>

#define TEAM_INFECTED 3
#define ZC_BOOMER     2
#define MINI_COUNT    3
#define MINI_SCALE    0.25
#define MINI_HEALTH   13

bool g_bMini[MAXPLAYERS + 1];

public Plugin myinfo = { name = "Mini Boomer Split", author = "", version = "0.1" };

public void OnPluginStart()
{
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

    float pos[3];
    GetClientAbsOrigin(victim, pos);

    DataPack dp;
    CreateDataTimer(0.2, Timer_SpawnMinis, dp, TIMER_FLAG_NO_MAPCHANGE);
    dp.WriteFloat(pos[0]); dp.WriteFloat(pos[1]); dp.WriteFloat(pos[2]);
}

Action Timer_SpawnMinis(Handle timer, DataPack dp)
{
    dp.Reset();
    float origin[3];
    origin[0] = dp.ReadFloat(); origin[1] = dp.ReadFloat(); origin[2] = dp.ReadFloat();

    float ang[3];
    for (int i = 0; i < MINI_COUNT; i++)
    {
        float pos[3];
        float rad = DegToRad(120.0 * i);   // spread so they don't spawn inside each other
        pos[0] = origin[0] + Cosine(rad) * 40.0;
        pos[1] = origin[1] + Sine(rad) * 40.0;
        pos[2] = origin[2] + 10.0;

        int mini = L4D2_SpawnSpecial(ZC_BOOMER, pos, ang);
        if (mini <= 0) continue;           // usually means no free client slot

        g_bMini[mini] = true;
        SetEntPropFloat(mini, Prop_Send, "m_flModelScale", MINI_SCALE);
        SetEntProp(mini, Prop_Data, "m_iMaxHealth", MINI_HEALTH);
        SetEntityHealth(mini, MINI_HEALTH);
    }
    return Plugin_Stop;
}
