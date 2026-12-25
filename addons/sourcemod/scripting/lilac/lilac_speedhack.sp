/*
    Little Anti-Cheat - Speedhack Module
    Copyright (C) 2026-2026 Ferks-FK

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

// ===== Constants =====
#define SPEEDHACK_NET_VETO_GRACE     20.0    // Seconds to keep suppressing after the network veto clears
#define SPEEDHACK_PAUSE_TAIL         3.0     // Seconds to keep skipping after a paused game resumes.
#define SPEEDHACK_CMDNUM_RATIO       1.5     // Command numbers per second must reach this x baseline.
#define SPEEDHACK_IGNORED_COOLDOWN   30.0    // Seconds between "ignored" lines per player.

// Shadow mode: only logs what a per-player rule would decide.
#define SHADOW_LEARN_SECS            30      // Seconds spent learning a player's normal.
#define SHADOW_MEMORY_SECS           60.0    // How slowly his normal follows him afterwards.
#define SHADOW_MIN_CONTRAST          1.5     // How far above his normal counts as suspicious.
#define SHADOW_NOTE_COOLDOWN         30.0    // Seconds between "not banned" lines per player.
#define SHADOW_CONTRAST_KEEP         3       // Recent suspicious seconds the decision looks at.

// Created time, log only: seconds of commands the client made beyond real time.
#define CREATED_DRAIN                0.25    // Seconds forgiven per second, so a slow drift never adds up.
#define CREATED_STALL_FADE           0.1     // How fast an unpaid stall is forgotten, per second.
#define CREATED_WARMUP               15      // First checks that never count: a stall may have started before them.
#define CREATED_NOTE_SECS            2.0     // Log from this many seconds on.
#define CREATED_LIMIT_SECS           5.0     // Marked as over the limit in the log.
#define CREATED_JUMP_SECS            10.0    // Numbers this far beyond the commands run are a counter jump.
#define CREATED_SESSION_MIN          60.0    // No session line for less than this.

#define HISTORY_SECS                 20      // The flagged second and the 19 before it.

// ===== Per-client state =====
static int speedhack_detection[MAXPLAYERS + 1];
static float player_avg_choke[MAXPLAYERS + 1];

// Network veto grace period tracking — GetGameTime() of the last tick the
// shared network veto (lilac_network_vetoed) flagged this client, 0.0 = never.
static float player_last_vetoed[MAXPLAYERS + 1];

// Shadow mode, per player.
static float shadow_normal[MAXPLAYERS + 1];
static float shadow_seed_sum[MAXPLAYERS + 1];
static int shadow_observed[MAXPLAYERS + 1];
static float shadow_contrast[MAXPLAYERS + 1][SHADOW_CONTRAST_KEEP];
static int shadow_contrast_count[MAXPLAYERS + 1];
static bool shadow_would_ban_logged[MAXPLAYERS + 1];
static float shadow_last_note[MAXPLAYERS + 1];
static float shadow_last_flag[MAXPLAYERS + 1];

// Server-wide
static ConVar g_hMaxCmdrate = null;
static bool g_bMaxCmdrateChecked = false;

// Game time seen on the previous check, to detect the game being paused.
static float g_flLastSpeedhackClock = -1.0;

// Engine time until which checks are skipped after a pause.
static float g_flSpeedhackPauseUntil = 0.0;

// Command numbers the client sent, to tell a real flood from a stalled clock.
static int   player_cmdnum_last[MAXPLAYERS + 1];
static int   player_cmdnum_repeats[MAXPLAYERS + 1];
static int   player_cmdnum_prev[MAXPLAYERS + 1];
static float player_cmdnum_time[MAXPLAYERS + 1];
static int   player_cmdnum_rate[MAXPLAYERS + 1];
static int   player_cmdnum_dups[MAXPLAYERS + 1];
static float player_ignored_note[MAXPLAYERS + 1];

// Telemetry only (lilac_telemetry 2).
static float player_pos_prev[MAXPLAYERS + 1][3];
static float player_pos_time[MAXPLAYERS + 1];
static float player_moved[MAXPLAYERS + 1];

static int   player_cmd_run[MAXPLAYERS + 1];
static int   player_cmd_run_prev[MAXPLAYERS + 1];

// Created time, see lilac_speedhack_created().
static int   created_num[MAXPLAYERS + 1];       // Highest number since the last check.
static int   created_num_prev[MAXPLAYERS + 1];  // Highest number before it.
static float created_secs[MAXPLAYERS + 1];      // Negative = behind, after a stall.
static float created_noted[MAXPLAYERS + 1];

// The whole map, for the session line.
static float session_time[MAXPLAYERS + 1];
static float session_made[MAXPLAYERS + 1];      // Seconds of commands made.
static float session_peak[MAXPLAYERS + 1];
static float session_stall[MAXPLAYERS + 1];
static int   session_over[MAXPLAYERS + 1][4];   // Checks at 1, 2, 3 and 5 seconds or more.
static int   session_jumps[MAXPLAYERS + 1];
static int   session_server_cmds[MAXPLAYERS + 1];
static int   session_flags[MAXPLAYERS + 1];
static float session_net[MAXPLAYERS + 1][3];    // Worst ping, loss and choke.

// Last seconds of each player, written when a second is flagged.
static int   history_run[MAXPLAYERS + 1][HISTORY_SECS];
static int   history_num[MAXPLAYERS + 1][HISTORY_SECS];
static float history_dt[MAXPLAYERS + 1][HISTORY_SECS];
static int   history_count[MAXPLAYERS + 1];

void lilac_speedhack_reset_client(int client)
{
    speedhack_detection[client] = 0;
    player_avg_choke[client] = 0.0;
    player_last_vetoed[client] = 0.0;
    player_cmdnum_last[client] = 0;
    player_cmdnum_repeats[client] = 0;
    player_cmdnum_prev[client] = 0;
    player_cmdnum_time[client] = 0.0;
    player_cmdnum_rate[client] = -1;
    player_cmdnum_dups[client] = 0;
    player_ignored_note[client] = 0.0;
    player_pos_time[client] = 0.0;
    player_moved[client] = 0.0;

    player_cmd_run[client] = 0;
    player_cmd_run_prev[client] = 0;
    created_num[client] = 0;
    created_num_prev[client] = 0;
    created_secs[client] = 0.0;
    created_noted[client] = 0.0;
    history_count[client] = 0;

    session_time[client] = 0.0;
    session_made[client] = 0.0;
    session_peak[client] = 0.0;
    session_stall[client] = 0.0;
    session_jumps[client] = 0;
    session_server_cmds[client] = 0;
    session_flags[client] = 0;

    for (int i = 0; i < 4; i++)
        session_over[client][i] = 0;
    for (int i = 0; i < 3; i++)
        session_net[client][i] = 0.0;

    shadow_normal[client] = 0.0;
    shadow_seed_sum[client] = 0.0;
    shadow_observed[client] = 0;
    shadow_contrast_count[client] = 0;
    shadow_would_ban_logged[client] = false;
    shadow_last_note[client] = 0.0;
    shadow_last_flag[client] = 0.0;

    lilac_tickbase_fix_reset_client(client);
}

static void lilac_speedhack_shadow_decide(int client, int count, float normal, float contrast)
{
    /* Same detection count the real rule asks for. */
    if (icvar[CVAR_SPEEDHACK] < SPEEDHACK_BAN_MIN
        || speedhack_detection[client] < icvar[CVAR_SPEEDHACK])
        return;

    int n = (shadow_contrast_count[client] < SHADOW_CONTRAST_KEEP)
        ? shadow_contrast_count[client] : SHADOW_CONTRAST_KEEP;

    float vals[SHADOW_CONTRAST_KEEP];
    for (int i = 0; i < n; i++)
        vals[i] = shadow_contrast[client][i];

    /* Median of the recent suspicious seconds. */
    for (int i = 1; i < n; i++) {
        float key = vals[i];
        int j = i - 1;

        while (j >= 0 && vals[j] > key) {
            vals[j + 1] = vals[j];
            j--;
        }

        vals[j + 1] = key;
    }

    if (n == 0)
        return;

    float median = vals[n / 2];
    bool would_ban = (median >= SHADOW_MIN_CONTRAST);

    if (would_ban) {
        if (shadow_would_ban_logged[client])
            return;

        shadow_would_ban_logged[client] = true;
    }
    else {
        /* Already would have been banned, later lines would only confuse. */
        if (shadow_would_ban_logged[client])
            return;

        float now = GetEngineTime();

        if (now - shadow_last_note[client] < SHADOW_NOTE_COOLDOWN)
            return;

        shadow_last_note[client] = now;
    }

    /* Several players over the limit at once points to a server event. */
    int others = 0;
    float flag_now = GetEngineTime();

    for (int i = 1; i <= MaxClients; i++) {
        if (i != client && is_player_valid(i)
            && shadow_last_flag[i] > 0.0 && flag_now - shadow_last_flag[i] <= 3.0)
            others++;
    }

    char sMessage[256];
    FormatEx(sMessage, sizeof(sMessage),
        "%s | Detection: %d | CmdsPerSec: %d | CmdnumRate: %d | Normal: %.0f | Contrast: %.1f | MedianContrast: %.1f | AvgChoke: %.2f | TickbaseRunaway: %d | Observed: %ds | OthersFlagged: %d",
        would_ban ? "WOULD BAN (today: no ban, choke gate)" : "not banned, looks normal for this player",
        speedhack_detection[client], count, player_cmdnum_rate[client], normal, contrast, median,
        player_avg_choke[client], lilac_tickbase_runaway(client), shadow_observed[client], others);

    lilac_log_speedhack_shadow(client, sMessage);
}

/* Learns each player's normal command rate, then judges the seconds over the
 * limit against it. This is diagnostic only: include low-choke players too,
 * so we can compare legitimate burst cases with confirmed speedhacks. */
static void lilac_speedhack_shadow(int client, int count, bool flagged)
{
    if (flagged)
        shadow_last_flag[client] = GetEngineTime();

    if (shadow_observed[client] < SHADOW_LEARN_SECS) {
        shadow_seed_sum[client] += float(count);

        if (++shadow_observed[client] == SHADOW_LEARN_SECS)
            shadow_normal[client] = shadow_seed_sum[client] / float(SHADOW_LEARN_SECS);

        return;
    }

    float normal = shadow_normal[client];

    if (flagged && normal > 0.0) {
        float contrast = float(count) / normal;

        shadow_contrast[client][shadow_contrast_count[client] % SHADOW_CONTRAST_KEEP] = contrast;
        shadow_contrast_count[client]++;

        lilac_speedhack_shadow_decide(client, count, normal, contrast);
    }

    shadow_normal[client] += (float(count) - normal) / SHADOW_MEMORY_SECS;
    shadow_observed[client]++;
}

/* How far the player moved since the previous check. */
static void lilac_speedhack_sample_moved(int client)
{
    float pos[3];

    GetClientAbsOrigin(client, pos);

    player_moved[client] = (player_pos_time[client] > 0.0)
        ? GetVectorDistance(pos, player_pos_prev[client]) : 0.0;

    player_pos_prev[client] = pos;
    player_pos_time[client] = GetEngineTime();
}

/* Called for every command the player runs. */
void lilac_speedhack_cmd(int client, int cmdnum, int tickcount)
{
    player_cmd_run[client]++;

    /* The server makes its own commands while a player loads or stalls. They
     * carry no tick, and may be numbered from zero. */
    if (tickcount <= 0)
        session_server_cmds[client]++;
    else if (cmdnum > created_num[client])
        created_num[client] = cmdnum;

    if (cmdnum == player_cmdnum_last[client])
        player_cmdnum_repeats[client]++;

    player_cmdnum_last[client] = cmdnum;
}

/* Command numbers per real second, over the time since the previous check. */
static void lilac_speedhack_sample_cmdnum(int client)
{
    float now = GetEngineTime();
    float dt = now - player_cmdnum_time[client];
    int delta = player_cmdnum_last[client] - player_cmdnum_prev[client];

    if (player_cmdnum_time[client] > 0.0 && dt > 0.2 && delta >= 0)
        player_cmdnum_rate[client] = RoundToNearest(float(delta) / dt);
    else
        player_cmdnum_rate[client] = -1;

    if (player_cmdnum_time[client] > 0.0) {
        lilac_speedhack_created(client, dt, player_cmd_run[client] - player_cmd_run_prev[client]);
    }

    player_cmd_run_prev[client] = player_cmd_run[client];

    player_cmdnum_dups[client] = player_cmdnum_repeats[client];
    player_cmdnum_repeats[client] = 0;

    player_cmdnum_prev[client] = player_cmdnum_last[client];
    player_cmdnum_time[client] = now;
}

/* The client numbers one command per tick of real time. The network can delay,
 * lose or bunch commands, but never make new ones: a stall is paid back by the
 * burst after it, and only a speedhack ends up ahead. Log only. */
static void lilac_speedhack_created(int client, float dt, int run)
{
    int num = created_num[client];
    int prev = created_num_prev[client];
    created_num[client] = 0;

    /* First check or a long gap: start over. */
    if (prev <= 0 || dt > 10.0 || GetClientTime(client) < 10.0) {
        created_num_prev[client] = num;
        created_secs[client] = 0.0;
        created_noted[client] = 0.0;
        history_count[client] = 0;
        return;
    }

    /* Nothing new, or only late commands. */
    if (num < prev)
        num = prev;

    int gained = num - prev;
    created_num_prev[client] = num;

    int slot = history_count[client]++ % HISTORY_SECS;
    history_run[client][slot] = run;
    history_num[client][slot] = gained;
    history_dt[client][slot] = dt;

    /* Read every time: the first map after a restart starts with a wrong one. */
    float interval = GetTickInterval();

    /* A counter jump runs nothing extra, so only commands that also ran count. */
    if (float(gained - run) * interval > CREATED_JUMP_SECS)
        session_jumps[client]++;

    float made = float((gained < run) ? gained : run) * interval;
    float secs = created_secs[client] + made - dt;

    if (secs > 0.0 && history_count[client] <= CREATED_WARMUP)
        secs = 0.0;

    if (secs > 0.0) {
        secs -= CREATED_DRAIN * dt;
        if (secs < 0.0)
            secs = 0.0;
    } else if (gained > 0) {
        /* Not during the stall itself, or a long one would not be paid back. */
        secs += CREATED_STALL_FADE * dt;
        if (secs > 0.0)
            secs = 0.0;
    }

    created_secs[client] = secs;
    lilac_speedhack_session_add(client, dt, made, secs);

    if (secs < 1.0)
        created_noted[client] = 0.0;

    /* Log again only when it keeps growing. */
    if (secs < CREATED_NOTE_SECS || secs < created_noted[client] + 1.0)
        return;

    created_noted[client] = secs;
    lilac_speedhack_log_history(client, "created");
}

static void lilac_speedhack_session_add(int client, float dt, float made, float secs)
{
    static const float steps[4] = {1.0, 2.0, 3.0, CREATED_LIMIT_SECS};
    float net[3];

    session_time[client] += dt;
    session_made[client] += made;

    if (secs > session_peak[client])
        session_peak[client] = secs;
    if (secs < session_stall[client])
        session_stall[client] = secs;

    for (int i = 0; i < 4; i++) {
        if (secs >= steps[i])
            session_over[client][i]++;
    }

    net[0] = GetClientAvgLatency(client, NetFlow_Both) * 1000.0;
    net[1] = GetClientAvgLoss(client, NetFlow_Incoming) * 100.0;
    net[2] = GetClientAvgChoke(client, NetFlow_Incoming) * 100.0;

    for (int i = 0; i < 3; i++) {
        if (net[i] > session_net[client][i])
            session_net[client][i] = net[i];
    }
}

/* One line per player and map, normal players included: without them there is
 * nothing to compare a suspect with. Log only. */
void lilac_speedhack_log_session(int client)
{
    if (session_time[client] < CREATED_SESSION_MIN)
        return;

    char sMessage[512];

    FormatEx(sMessage, sizeof(sMessage),
        "session: %.0fs | Peak: %.2f | WorstStall: %.1f | Speed: %.1f%% | Over1/2/3/5s: %d/%d/%d/%d | OldRuleFlags: %d | Jumps: %d | ServerCmds: %d | MaxPing: %.0f | MaxLoss: %.1f | MaxChoke: %.1f | Tickrate: %.1f",
        session_time[client], session_peak[client], session_stall[client],
        session_made[client] / session_time[client] * 100.0,
        session_over[client][0], session_over[client][1],
        session_over[client][2], session_over[client][3],
        session_flags[client], session_jumps[client], session_server_cmds[client],
        session_net[client][0], session_net[client][1], session_net[client][2],
        1.0 / GetTickInterval());

    lilac_log_speedhack_shadow(client, sMessage);
    session_time[client] = 0.0;
}

/* What the player sent in the last seconds, oldest first. A stall shows low
 * counts before the burst, a speedhack does not. Log only. */
static void lilac_speedhack_log_history(int client, const char[] title)
{
    int total = history_count[client];
    int n = (total < HISTORY_SECS) ? total : HISTORY_SECS;
    char sRun[160], sNum[160], map[64];
    float span = 0.0;

    for (int i = total - n; i < total; i++) {
        int slot = i % HISTORY_SECS;

        Format(sRun, sizeof(sRun), "%s%s%d", sRun, (i > total - n) ? "," : "", history_run[client][slot]);
        Format(sNum, sizeof(sNum), "%s%s%d", sNum, (i > total - n) ? "," : "", history_num[client][slot]);
        span += history_dt[client][slot];
    }

    char sNet[192], sMessage[1024];
    lilac_network_format(client, sNet, sizeof(sNet));
    GetCurrentMap(map, sizeof(map));

    FormatEx(sMessage, sizeof(sMessage),
        "%s: %.1fs more than real time%s | Detection: %d | Run: %s | Cmdnum: %s | Span: %.1fs | LastNumber: %d | AvgChoke: %.2f | Moved: %.0f | Alive: %d | Map: %s | DemoTick: %d | %s",
        title, created_secs[client], (created_secs[client] >= CREATED_LIMIT_SECS) ? " OVER LIMIT" : "",
        speedhack_detection[client], sRun, sNum, span, created_num_prev[client],
        player_avg_choke[client], player_moved[client], IsPlayerAlive(client), map, lilac_demo_tick(), sNet);

    lilac_log_speedhack_shadow(client, sMessage);
}

void lilac_speedhack_update_choke(int client)
{
    float choke = GetClientAvgChoke(client, NetFlow_Incoming);

    /* Impossible values are corrupted accounting (tickbase manipulation),
     * not a bad connection, so they must not block the ban gate. */
    if (choke > NET_CHOKE_VALID_MAX)
        choke = 0.0;

    player_avg_choke[client] =
        (0.25 * choke) +
        (0.75 * player_avg_choke[client]);
}

public Action timer_check_speedhack(Handle timer)
{
    if (!icvar[CVAR_ENABLE] || !icvar[CVAR_SPEEDHACK])
        return Plugin_Continue;

    if (tick_rate <= 0)
        return Plugin_Continue;

    if (lilac_server_is_lagging()) {
        lilac_server_lag_log_once();

        return Plugin_Continue;
    } else {
        lilac_server_lag_reset_log();
    }

    float now = GetGameTime();

    /* Game time doesn't move while the game is paused, but players keep
     * sending commands, which looks like a speedhack. Skip the check
     * while paused. */
    if (now == g_flLastSpeedhackClock) {
        g_flLastSpeedhackClock = now;
        g_flSpeedhackPauseUntil = GetEngineTime() + SPEEDHACK_PAUSE_TAIL;

        return Plugin_Continue;
    }

    g_flLastSpeedhackClock = now;

    /* The commands of the pause still sit inside the 1 s window for a
     * moment after the clock moves again. */
    if (GetEngineTime() < g_flSpeedhackPauseUntil)
        return Plugin_Continue;

    int baseline = tick_rate;
    if (!g_bMaxCmdrateChecked) {
        g_hMaxCmdrate = FindConVar("sv_maxcmdrate");
        g_bMaxCmdrateChecked = true;
    }
    if (g_hMaxCmdrate != null && g_hMaxCmdrate.IntValue > baseline)
        baseline = g_hMaxCmdrate.IntValue;

    for (int client = 1; client <= MaxClients; client++) {
        if (!is_player_valid(client) || IsFakeClient(client))
            continue;

        if (playerinfo_banned_flags[client][CHEAT_SPEEDHACK])
            continue;

        /* Update unconditionally so it's primed by the time the grace
         * period below needs to read it, same reasoning as before. */
        lilac_speedhack_update_choke(client);
        lilac_speedhack_sample_cmdnum(client);

        if (icvar[CVAR_TELEMETRY] & TELEMETRY_SPEEDHACK)
            lilac_speedhack_sample_moved(client);

        bool vetoed = lilac_network_vetoed(client);
        if (vetoed)
            player_last_vetoed[client] = now;

        /* Player just connected, buffer may not be representative yet. */
        if (GetClientTime(client) < 10.0)
            continue;

        if (!IsPlayerAlive(client))
            continue;

        /* ===== Network veto (shared with aimbot/aimlock) =====
         * Vetoes on ping, jitter, loss or choke in either direction — far
         * tighter and more accurate than a bespoke per-module check, and the
         * data is already being sampled at 10Hz regardless of who reads it.
         *
         * A stall/backlog caused by bad connectivity doesn't necessarily end
         * the instant the veto clears — the server may still be draining
         * commands that queued up during the bad stretch. Keep suppressing
         * for a tail after the veto lifts, same role the old loss-only grace
         * period served. */
        if (vetoed
            || (player_last_vetoed[client] > 0.0
                && (now - player_last_vetoed[client]) < SPEEDHACK_NET_VETO_GRACE))
        {
            continue;
        }

        /* Count usercmds processed in the last second. */
        int count = lilac_recent_cmd_count(client, now);

        bool flagged = (float(count) > float(baseline) * SPEEDHACK_CMD_RATIO);

        /* The count can be inflated without the client sending more commands
         * (a paused clock piles every stamp on one value). The command
         * numbers it sent per real second are not, so they must agree. */
        if (flagged && lilac_speedhack_cmdnum_disagrees(client, baseline))
            lilac_speedhack_log_ignored(client, count, baseline);
        else if (flagged)
            lilac_detected_speedhack(client, count, baseline);

        if (icvar[CVAR_TELEMETRY] & TELEMETRY_SPEEDHACK)
            lilac_speedhack_shadow(client, count, flagged);
    }

    return Plugin_Continue;
}

/* True when the command numbers show a normal rate. No data, no veto. */
static bool lilac_speedhack_cmdnum_disagrees(int client, int baseline)
{
    if (player_cmdnum_rate[client] < 0)
        return false;

    return float(player_cmdnum_rate[client]) < float(baseline) * SPEEDHACK_CMDNUM_RATIO;
}

static void lilac_speedhack_log_ignored(int client, int count, int baseline)
{
    float now = GetEngineTime();

    if (!icvar[CVAR_LOG] || now - player_ignored_note[client] < SPEEDHACK_IGNORED_COOLDOWN)
        return;

    player_ignored_note[client] = now;

    lilac_log_setup_client(client);
    Format(line_buffer, sizeof(line_buffer),
        "%s speedhack count ignored, command numbers are normal (CmdsPerSec: %d | CmdnumRate: %d | Dups: %d | ExpectedMax: ~%d).",
        line_buffer, count, player_cmdnum_rate[client], player_cmdnum_dups[client],
        RoundToFloor(float(baseline) * SPEEDHACK_CMD_RATIO));

    lilac_log(true);
}

static void lilac_detected_speedhack(int client, int cmdcount, int baseline)
{
    if (playerinfo_banned_flags[client][CHEAT_SPEEDHACK])
        return;

    if (lilac_forward_allow_cheat_detection(client, CHEAT_SPEEDHACK) == false)
        return;

    /* Detection expires in 10 minutes. */
    CreateTimer(600.0, timer_decrement_speedhack, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);

    ++speedhack_detection[client];

    session_flags[client]++;
    lilac_speedhack_log_history(client, "history");

    char sNet[192];
    lilac_network_format(client, sNet, sizeof(sNet));

    /* Where the player's clock is relative to the server, in ticks. */
    float ahead = playerinfo_time_usercmd[client][playerinfo_index[client]]
        - float(GetGameTickCount()) * GetTickInterval();

    /* Telemetry: what the player was doing and how his client is set up. */
    char sExtra[192];
    sExtra[0] = '\0';

    if (icvar[CVAR_TELEMETRY] & TELEMETRY_SPEEDHACK) {
        char sCmdrate[16], sUpdaterate[16];

        GetClientInfo(client, "cl_cmdrate", sCmdrate, sizeof(sCmdrate));
        GetClientInfo(client, "cl_updaterate", sUpdaterate, sizeof(sUpdaterate));

        FormatEx(sExtra, sizeof(sExtra),
            " | Moved: %.0f | Flags: %d | MoveType: %d | cl_cmdrate: %s | cl_updaterate: %s",
            player_moved[client], GetEntityFlags(client),
            view_as<int>(GetEntityMoveType(client)), sCmdrate, sUpdaterate);
    }

    char sDetails[640];
    Format(sDetails, sizeof(sDetails),
        "Detection: %d | CmdsPerSec: %d | CmdnumRate: %d | Dups: %d | ExpectedMax: ~%d | AvgChoke: %.2f | Ahead: %.0f | Current TPS: %d | Baseline TPS: %d | Tickrate: %d | %s%s",
        speedhack_detection[client], cmdcount,
        player_cmdnum_rate[client], player_cmdnum_dups[client],
        RoundToFloor(float(baseline) * SPEEDHACK_CMD_RATIO),
        player_avg_choke[client],
        ahead / GetTickInterval(),
        g_iCurrentTPS,
        RoundToNearest(g_fTPSBaselineEWMA),
        g_iServerTickrate,
        sNet, sExtra);

    lilac_save_player_details(client, sDetails);
    lilac_forward_client_cheat(client, CHEAT_SPEEDHACK);

    /* Don't log the first detection. */
    if (speedhack_detection[client] < 2)
        return;

    lilac_discord_report(client, CHEAT_SPEEDHACK, DISCORD_SUSPECT);

    if (icvar[CVAR_CHEAT_WARN])
        lilac_warn_admins(client, CHEAT_SPEEDHACK, speedhack_detection[client]);

    if (icvar[CVAR_LOG]) {
        lilac_log_setup_client(client);
        Format(line_buffer, sizeof(line_buffer),
            "%s is suspected of using a speedhack (%s).",
            line_buffer, sDetails);

        lilac_log(true);

        if (icvar[CVAR_LOG_EXTRA] == 2)
            lilac_log_extra(client);
    }
    database_log(client, "speedhack", speedhack_detection[client], float(cmdcount), 0.0);

    if (speedhack_detection[client] >= icvar[CVAR_SPEEDHACK]
        && icvar[CVAR_SPEEDHACK] >= SPEEDHACK_BAN_MIN
        && player_avg_choke[client] < 0.10) {

        if (icvar[CVAR_LOG]) {
            lilac_log_setup_client(client);
            Format(line_buffer, sizeof(line_buffer),
                "%s %s for Speedhack.", line_buffer, LILAC_BANNED_TEXT(CHEAT_SPEEDHACK));

            lilac_log(true);

            if (icvar[CVAR_LOG_EXTRA])
                lilac_log_extra(client);
        }
        database_log(client, "speedhack", DATABASE_BAN);

        playerinfo_banned_flags[client][CHEAT_SPEEDHACK] = true;
        lilac_ban_client(client, CHEAT_SPEEDHACK);
    }
}

public Action timer_decrement_speedhack(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);

    if (!is_player_valid(client))
        return Plugin_Continue;

    if (speedhack_detection[client] > 0)
        speedhack_detection[client]--;

    return Plugin_Continue;
}
