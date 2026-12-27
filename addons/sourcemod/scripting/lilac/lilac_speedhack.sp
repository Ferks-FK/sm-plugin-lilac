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
#define SPEEDHACK_PAUSE_TAIL         3.0     // Seconds to keep skipping after a paused game resumes.
#define SPEEDHACK_CHOKE_CHECKS       2       // Checks in a row with a fake choke, one per second.

// Created time: seconds of commands the client made beyond real time.
#define CREATED_DRAIN                0.25    // Seconds forgiven per second, so a slow drift never adds up.
#define CREATED_STALL_FADE           0.1     // How fast an unpaid stall is forgotten, per second.
#define CREATED_NORMAL_RATE          0.9     // Only forgotten in seconds with this much of the normal rate.
#define CREATED_WARMUP               15      // First checks that never count: a stall may have started before them.
#define CREATED_DETECT_SECS          3.0     // Every time this many are created is one detection.
#define CREATED_JUMP_SECS            10.0    // Numbers this far beyond the commands run are a counter jump.
#define CREATED_SESSION_MIN          60.0    // No session line for less than this.

#define HISTORY_SECS                 20      // Seconds shown in the log line.

// ===== Per-client state =====
static int speedhack_detection[MAXPLAYERS + 1];
static int choke_checks[MAXPLAYERS + 1];
static int cmds_run[MAXPLAYERS + 1];            // Since the last check.

// Game time seen on the previous check, to detect the game being paused.
static float g_flLastSpeedhackClock = -1.0;

// Engine time until which checks are skipped after a pause.
static float g_flSpeedhackPauseUntil = 0.0;

// Created time, see lilac_speedhack_created().
static float created_time[MAXPLAYERS + 1];      // When the last check ran.
static int   created_tick[MAXPLAYERS + 1];      // Server tick of the last check.
static int   created_num[MAXPLAYERS + 1];       // Highest number since the last check.
static int   created_num_prev[MAXPLAYERS + 1];  // Highest number before it.
static float created_secs[MAXPLAYERS + 1];      // Negative = behind, after a stall.
static float created_level[MAXPLAYERS + 1];     // The same without the stalls, never below it.
static float created_counted[MAXPLAYERS + 1];   // Seconds already turned into detections.

// The whole map, for the session line.
static float session_time[MAXPLAYERS + 1];
static float session_made[MAXPLAYERS + 1];      // Seconds of commands made.
static float session_peak[MAXPLAYERS + 1];
static float session_stall[MAXPLAYERS + 1];
static int   session_over[MAXPLAYERS + 1][4];   // Checks at 1, 2, 3 and 5 seconds or more.
static int   session_jumps[MAXPLAYERS + 1];
static int   session_server_cmds[MAXPLAYERS + 1];
static float session_net[MAXPLAYERS + 1][3];    // Worst ping, loss and choke.

// Last seconds of each player, shown in the log line.
static int   history_run[MAXPLAYERS + 1][HISTORY_SECS];
static int   history_num[MAXPLAYERS + 1][HISTORY_SECS];
static float history_dt[MAXPLAYERS + 1][HISTORY_SECS];
static int   history_count[MAXPLAYERS + 1];

void lilac_speedhack_reset_client(int client)
{
    speedhack_detection[client] = 0;
    choke_checks[client] = 0;
    cmds_run[client] = 0;

    created_time[client] = 0.0;
    created_num[client] = 0;
    created_num_prev[client] = 0;
    created_secs[client] = 0.0;
    created_level[client] = 0.0;
    created_counted[client] = 0.0;
    history_count[client] = 0;

    session_time[client] = 0.0;
    session_made[client] = 0.0;
    session_peak[client] = 0.0;
    session_stall[client] = 0.0;
    session_jumps[client] = 0;
    session_server_cmds[client] = 0;

    for (int i = 0; i < 4; i++)
        session_over[client][i] = 0;
    for (int i = 0; i < 3; i++)
        session_net[client][i] = 0.0;
}

/* Called for every command the player runs. */
void lilac_speedhack_cmd(int client, int cmdnum, int tickcount)
{
    cmds_run[client]++;

    /* The server makes its own commands while a player loads or stalls. They
     * carry no tick, and may be numbered from zero. */
    if (tickcount <= 0)
        session_server_cmds[client]++;
    else if (cmdnum > created_num[client])
        created_num[client] = cmdnum;
}

public Action timer_check_speedhack(Handle timer)
{
    if (!icvar[CVAR_ENABLE] || !icvar[CVAR_SPEEDHACK])
        return Plugin_Continue;

    if (lilac_server_is_lagging()) {
        lilac_server_lag_log_once();

        return Plugin_Continue;
    } else {
        lilac_server_lag_reset_log();
    }

    /* Game time doesn't move while the game is paused. Skip the check until
     * a moment after it resumes. */
    float now = GetGameTime();

    if (now == g_flLastSpeedhackClock) {
        g_flSpeedhackPauseUntil = GetEngineTime() + SPEEDHACK_PAUSE_TAIL;

        return Plugin_Continue;
    }

    g_flLastSpeedhackClock = now;

    if (GetEngineTime() < g_flSpeedhackPauseUntil)
        return Plugin_Continue;

    for (int client = 1; client <= MaxClients; client++) {
        if (!is_player_valid(client) || IsFakeClient(client))
            continue;

        if (playerinfo_banned_flags[client][CHEAT_SPEEDHACK])
            continue;

        lilac_speedhack_created(client);
        lilac_speedhack_check_choke(client);
    }

    return Plugin_Continue;
}

/* The client tells the server how many packets it held back. A cheat sends a
 * fake number, so that the server stops correcting its clock. */
static void lilac_speedhack_check_choke(int client)
{
    if (GetClientTime(client) < 10.0 || !lilac_network_fake_choke(client)) {
        choke_checks[client] = 0;
        return;
    }

    /* Once each time it starts. */
    if (++choke_checks[client] != SPEEDHACK_CHOKE_CHECKS)
        return;

    float choke = GetClientAvgChoke(client, NetFlow_Incoming) * 100.0;
    char sDetails[48];

    FormatEx(sDetails, sizeof(sDetails), "Fake choke: %.0f%%", choke);
    lilac_speedhack_detected(client, sDetails, choke, true);
}

/* The client numbers one command per tick of real time. The network can delay,
 * lose or bunch commands, but never make new ones: a stall is paid back by the
 * burst after it, and only a speedhack ends up ahead. */
static void lilac_speedhack_created(int client)
{
    float now = GetEngineTime();
    float dt = now - created_time[client];
    int run = cmds_run[client];
    int num = created_num[client];
    int prev = created_num_prev[client];

    /* Read every time: the first map after a restart starts with a wrong one. */
    float interval = GetTickInterval();

    /* Players follow the server clock: if it ran ahead of real time, nobody
     * created that time. */
    float server = float(GetGameTickCount() - created_tick[client]) * interval;
    if (server > dt)
        dt = server;

    created_time[client] = now;
    created_tick[client] = GetGameTickCount();
    cmds_run[client] = 0;
    created_num[client] = 0;

    /* First check or a long gap: start over. */
    if (prev <= 0 || dt > 10.0 || GetClientTime(client) < 10.0) {
        created_num_prev[client] = num;
        created_secs[client] = 0.0;
        created_level[client] = 0.0;
        created_counted[client] = 0.0;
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

    /* A counter jump runs nothing extra, so only commands that also ran count. */
    if (float(gained - run) * interval > CREATED_JUMP_SECS)
        session_jumps[client]++;

    float made = float((gained < run) ? gained : run) * interval;
    float secs = created_secs[client] + made - dt;

    if (secs > 0.0 && history_count[client] <= CREATED_WARMUP)
        secs = 0.0;

    float level = created_level[client];

    if (secs > 0.0) {
        level -= CREATED_DRAIN * dt;
        secs -= CREATED_DRAIN * dt;
        if (secs < 0.0)
            secs = 0.0;
    } else if (float(gained) * interval > CREATED_NORMAL_RATE * dt) {
        /* Not during a stall or a slow line, the late commands still come. */
        level -= CREATED_DRAIN * dt;
        secs += CREATED_STALL_FADE * dt;
        if (secs > 0.0)
            secs = 0.0;
    }

    if (level < secs)
        level = secs;

    created_secs[client] = secs;
    created_level[client] = level;
    lilac_speedhack_session_add(client, dt, made, secs);

    /* Not by secs: a stall lowers it, and the burst after it would count the
     * same seconds again. */
    if (level < 1.0)
        created_counted[client] = 0.0;

    /* A line that was N seconds late can pay back N seconds at once. */
    float delay = session_net[client][0] / 1000.0;

    if (secs < created_counted[client] + CREATED_DETECT_SECS + delay)
        return;

    created_counted[client] += CREATED_DETECT_SECS;
    lilac_speedhack_report_created(client, secs);
}

/* Shows what the player sent in the last seconds, oldest first. A stall has
 * low counts before the burst, a speedhack does not. */
static void lilac_speedhack_report_created(int client, float secs)
{
    int total = history_count[client];
    int n = (total < HISTORY_SECS) ? total : HISTORY_SECS;
    char sRun[160], sNum[160], sDetails[400];
    float span = 0.0;

    for (int i = total - n; i < total; i++) {
        int slot = i % HISTORY_SECS;

        Format(sRun, sizeof(sRun), "%s%s%d", sRun, (i > total - n) ? "," : "", history_run[client][slot]);
        Format(sNum, sizeof(sNum), "%s%s%d", sNum, (i > total - n) ? "," : "", history_num[client][slot]);
        span += history_dt[client][slot];
    }

    FormatEx(sDetails, sizeof(sDetails), "Created time: %.1fs | Run: %s | Cmdnum: %s | Span: %.1fs",
        secs, sRun, sNum, span);
    lilac_speedhack_detected(client, sDetails, secs, false);
}

static void lilac_speedhack_detected(int client, const char[] details, float value, bool proof)
{
    if (lilac_forward_allow_cheat_detection(client, CHEAT_SPEEDHACK) == false)
        return;

    /* Detection expires in 10 minutes. */
    CreateTimer(600.0, timer_decrement_speedhack, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);

    ++speedhack_detection[client];

    char sNet[192], sDetails[640];
    lilac_network_format(client, sNet, sizeof(sNet));
    FormatEx(sDetails, sizeof(sDetails), "Detection: %d | %s | %s",
        speedhack_detection[client], details, sNet);

    lilac_save_player_details(client, sDetails);
    lilac_forward_client_cheat(client, CHEAT_SPEEDHACK);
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
    database_log(client, "speedhack", speedhack_detection[client], value, 0.0);

    /* A fake choke is proof by itself. */
    if (icvar[CVAR_SPEEDHACK] < SPEEDHACK_BAN_MIN
        || (!proof && speedhack_detection[client] < icvar[CVAR_SPEEDHACK]))
        return;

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

public Action timer_decrement_speedhack(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);

    if (!is_player_valid(client))
        return Plugin_Continue;

    if (speedhack_detection[client] > 0)
        speedhack_detection[client]--;

    return Plugin_Continue;
}

static void lilac_speedhack_session_add(int client, float dt, float made, float secs)
{
    static const float steps[4] = {1.0, 2.0, 3.0, 5.0};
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
        "session: %.0fs | Peak: %.2f | WorstStall: %.1f | Speed: %.1f%% | Over1/2/3/5s: %d/%d/%d/%d | Jumps: %d | ServerCmds: %d | MaxPing: %.0f | MaxLoss: %.1f | MaxChoke: %.1f | Tickrate: %.1f",
        session_time[client], session_peak[client], session_stall[client],
        session_made[client] / session_time[client] * 100.0,
        session_over[client][0], session_over[client][1],
        session_over[client][2], session_over[client][3],
        session_jumps[client], session_server_cmds[client],
        session_net[client][0], session_net[client][1], session_net[client][2],
        1.0 / GetTickInterval());

    lilac_log_speedhack_shadow(client, sMessage);
    session_time[client] = 0.0;
}
