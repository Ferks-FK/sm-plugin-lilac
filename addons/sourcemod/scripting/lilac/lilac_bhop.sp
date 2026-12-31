/*
	Little Anti-Cheat
	Copyright (C) 2018-2023 J_Tanzanite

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

/* Up to this tickrate, a streak only counts with the key down for up to
 * BHOP_KEY_TICKS per hop. */
#define BHOP_KEY_TICKRATE     50
#define BHOP_KEY_TICKS       1.2

/* The ratio line: enough of the last hops were perfect, with few key presses. */
#define BHOP_RATIO_HOPS       20
#define BHOP_RATIO_PERFECT    16
#define BHOP_RATIO_PRESSES     2 /* Per hop, on average. */
#define BHOP_RATIO_GROUND      8 /* Ticks on the ground, more isn't a hop. */

static int jump_ticks[MAXPLAYERS + 1];
static int jump_presses[MAXPLAYERS + 1];
static int perfect_bhops[MAXPLAYERS + 1];
static int next_bhop[MAXPLAYERS + 1];
static int detections[MAXPLAYERS + 1];
static int air_ticks[MAXPLAYERS + 1];

static int hop_air[MAXPLAYERS + 1];
static int hop_ground[MAXPLAYERS + 1];
static int hop_presses[MAXPLAYERS + 1];
static int ratio_hops[MAXPLAYERS + 1];
static int ratio_perfect[MAXPLAYERS + 1];
static int ratio_presses[MAXPLAYERS + 1];

static void bhop_reset(int client)
{
	/* -1 because the initial jump doesn't count. */
	jump_ticks[client] = -1;
	jump_presses[client] = -1;
	perfect_bhops[client] = -1;
	next_bhop[client] = GetGameTickCount();
	air_ticks[client] = 0;
}

void lilac_bhop_reset_client(int client)
{
	bhop_reset(client);
	detections[client] = 0;

	hop_air[client] = 0;
	hop_ground[client] = 0;
	hop_presses[client] = 0;
	bhop_ratio_reset(client);
}

static void bhop_ratio_reset(int client)
{
	ratio_hops[client] = 0;
	ratio_perfect[client] = 0;
	ratio_presses[client] = 0;
}

void lilac_bhop_check(int client, const int buttons, int last_buttons)
{
	/* Player already banned / logged enough, no need to test anything. */
	if (playerinfo_banned_flags[client][CHEAT_BHOP])
		return;

	bool pressed = (buttons & IN_JUMP) && !(last_buttons & IN_JUMP);
	bool ground = (GetEntityFlags(client) & FL_ONGROUND) != 0;

	if ((buttons & IN_JUMP))
		jump_ticks[client]++;

	if (pressed)
		jump_presses[client]++;

	if (icvar[CVAR_TELEMETRY] & TELEMETRY_BHOP)
		bhop_ratio_check(client, pressed, ground);

	/* Airborne: accumulate air time and stop, nothing to evaluate here. */
	if (!ground) {
		air_ticks[client]++;
		return;
	}

	if (pressed) {
		if (GetGameTickCount() > next_bhop[client]) {
			/* Real jumps spend time airborne. Guards against FL_ONGROUND
			 * flickering on stairs, debris and geometry corners.
			 * Only applies once a streak is running (perfect_bhops >= 0) —
			 * the very first jump of a streak has no prior air-time to
			 * validate against, so requiring one here silently ate every
			 * streak's first real bhop. */
			if (perfect_bhops[client] >= 0 && air_ticks[client] < 4) {
				air_ticks[client] = 0;
				return;
			}

			next_bhop[client] = GetGameTickCount() + bhop_settings[BHOP_INDEX_AIR];
			perfect_bhops[client]++;
			air_ticks[client] = 0;
			check_bhop_max(client);
		}
		else {
			/* Short jump (low ceiling) or lag, the streak ends here. */
			check_bhop_min(client);
			bhop_reset(client);
		}
	}
	else {
		check_bhop_min(client);
		bhop_reset(client);
	}
}

/* Log only: sees the cheats that miss on purpose before the streak is long
 * enough for check_bhop_min. */
static void bhop_ratio_check(int client, bool pressed, bool ground)
{
	if (pressed)
		hop_presses[client]++;

	if (!ground) {
		if (hop_ground[client]) {
			hop_ground[client] = 0;
			hop_air[client] = 0;
		}

		hop_air[client]++;
		return;
	}

	hop_ground[client]++;

	if (!pressed)
		return;

	int presses = hop_presses[client];
	bool hop = hop_air[client] > bhop_settings[BHOP_INDEX_AIR]
		&& hop_ground[client] <= BHOP_RATIO_GROUND;

	hop_presses[client] = 0;
	hop_air[client] = 0;

	if (!hop)
		return;

	ratio_hops[client]++;
	ratio_presses[client] += presses;

	if (hop_ground[client] == 1)
		ratio_perfect[client]++;

	if (ratio_hops[client] < BHOP_RATIO_HOPS)
		return;

	if (ratio_perfect[client] >= BHOP_RATIO_PERFECT
		&& ratio_presses[client] <= BHOP_RATIO_PRESSES * BHOP_RATIO_HOPS
		&& icvar[CVAR_LOG]
		&& lilac_forward_allow_cheat_detection(client, CHEAT_BHOP))
		lilac_log_client(client, LOG_EXTRA_ALL,
			"bhop ratio: %d of %d hops were perfect | Presses: %d. Log only, not a detection.",
			ratio_perfect[client], ratio_hops[client], ratio_presses[client]);

	bhop_ratio_reset(client);
}

/* On low tickrates trained players hit every hop, but they keep the key down
 * longer than a cheat. */
static bool bhop_human_key(int client)
{
	return tick_rate <= BHOP_KEY_TICKRATE
		&& jump_ticks[client] > RoundToFloor(perfect_bhops[client] * BHOP_KEY_TICKS) + 1;
}

static void check_bhop_max(int client)
{
	/* Invalid max, disable max bhop bans. */
	if (bhop_settings[BHOP_INDEX_MAX] < bhop_settings_min[BHOP_INDEX_MAX])
		return;

	if (perfect_bhops[client] < bhop_settings[BHOP_INDEX_MAX])
		return;

	/* check_bhop_min logs it when the streak ends. */
	if (bhop_human_key(client))
		return;

	if (lilac_forward_allow_cheat_detection(client, CHEAT_BHOP) == false)
		return;

	/* Client just hit the max threshhold, insta ban. */
	lilac_detected_bhop(client, true, true);
	lilac_ban_bhop(client);
}

static void check_bhop_min(int client)
{
	/* Invalid min-Bhop settings. */
	if (bhop_settings[BHOP_INDEX_MIN] < bhop_settings_min[BHOP_INDEX_MIN])
		return;

	if (perfect_bhops[client] < bhop_settings[BHOP_INDEX_MIN])
		return;

	if (bhop_human_key(client)) {
		if (icvar[CVAR_LOG] && lilac_forward_allow_cheat_detection(client, CHEAT_BHOP))
			lilac_log_client(client, LOG_EXTRA_ALL,
				"bhop streak: %d perfect hops, key held like a person | JumpTicks: %d | Presses: %d. Log only, not a detection.",
				perfect_bhops[client], jump_ticks[client], jump_presses[client]);

		return;
	}

	/* Jump ticks buffer is set and jump ticks is higher than max, ignore.
	 * Scales with the streak length instead of a fixed ceiling — a fixed
	 * JUMP+MIN budget let streaks longer than that (but short of MAX)
	 * escape detection entirely, since a near-perfect script adds roughly
	 * one jump tick per bhop. */
	if (bhop_settings[BHOP_INDEX_JUMP] > -1
		&& jump_ticks[client] > perfect_bhops[client]
		+ bhop_settings[BHOP_INDEX_JUMP])
		return;

	if (lilac_forward_allow_cheat_detection(client, CHEAT_BHOP) == false)
		return;

	lilac_detected_bhop(client, false, false);
}

static void lilac_detected_bhop(int client, bool force_log, bool banning)
{
	++detections[client];

	char sDetails[512];
	Format(sDetails, sizeof(sDetails), "Detection: %d | Bhops: %d | JumpTicks: %d | Presses: %d",
	detections[client], perfect_bhops[client], jump_ticks[client], jump_presses[client]);

	lilac_save_player_details(client, sDetails);
	lilac_forward_client_cheat(client, CHEAT_BHOP);

	/* Detection expires in 10 minutes. */
	CreateTimer(600.0, timer_decrement_bhop, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);

	bool reached_total = detections[client] >= bhop_settings[BHOP_INDEX_TOTAL];

	if (icvar[CVAR_LOG])
		lilac_log_client(client, LOG_EXTRA_ALL,
			"is suspected of using Bhop (%s).", sDetails);

	/* The first detection only goes to the log, unless it's already going to
	 * ban. */
	if (detections[client] < 2 && !force_log && !reached_total)
		return;

	if (!banning && !reached_total)
		lilac_discord_report(client, CHEAT_BHOP, DISCORD_SUSPECT);

	if (icvar[CVAR_CHEAT_WARN]
		&& !banning
		&& !reached_total)
		lilac_warn_admins(client, CHEAT_BHOP, detections[client]);

	database_log(client, "bhop", detections[client], float(perfect_bhops[client]), float(jump_ticks[client]));

	if (reached_total)
		lilac_ban_bhop(client);
}

static void lilac_ban_bhop(int client)
{
	/* Already been banned, ignore. */
	if (playerinfo_banned_flags[client][CHEAT_BHOP])
		return;

	playerinfo_banned_flags[client][CHEAT_BHOP] = true;

	if (icvar[CVAR_LOG])
		lilac_log_client(client, LOG_EXTRA_BAN,
			"%s for Bhop.", LILAC_DETECTED_BANNED_TEXT(CHEAT_BHOP));
	database_log(client, "bhop", DATABASE_BAN);

	lilac_ban_client(client, CHEAT_BHOP);
}

public Action timer_decrement_bhop(Handle timer, int userid)
{
	int client;

	client = GetClientOfUserId(userid);

	if (!is_player_valid(client))
		return Plugin_Continue;

	if (detections[client] > 0)
		detections[client]--;

	return Plugin_Continue;
}
