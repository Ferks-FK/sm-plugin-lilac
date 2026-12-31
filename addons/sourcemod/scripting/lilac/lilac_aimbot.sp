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

static int aimbot_detection[MAXPLAYERS + 1];
static int aimbot_timertick[MAXPLAYERS + 1];
static int aimbot_autoshoot[MAXPLAYERS + 1];
static int aimbot_smooth_streak[MAXPLAYERS + 1];

/* Last shot of each player, from weapon_fire. */
static int aimbot_fire_index[MAXPLAYERS + 1];
static int aimbot_fire_tick[MAXPLAYERS + 1];

/* Clicks of the attack key, for the Autoshoot test on slow servers. */
static int click_length[MAXPLAYERS + 1]; /* Commands of the click that is down. */
static int click_row[MAXPLAYERS + 1];    /* Clicks of a single command in a row. */
static float click_slow[MAXPLAYERS + 1]; /* Share of 3 commands among the clicks of 2 and 3. */

enum struct AimCheck {
	bool hit;         /* Counts as a detection. */
	int flags;        /* Every sign, also the ones that didn't count. */
	float delta;
	float total;
	float final_dist; /* -1 when the snap test was skipped. */
}

/* Per map counters, for the session line. */
enum {
	AIMSTAT_KILLS,
	AIMSTAT_SKIPPED,
	AIMSTAT_NO_SHOT,
	AIMSTAT_DETECTED,
	AIMSTAT_VETOED,
	AIMSTAT_NOT_COUNTED,
	AIMSTAT_MAX
};
static int aimbot_stats[MAXPLAYERS + 1][AIMSTAT_MAX];

/* Signs taken on every bullet that hits. The ones with a flag in aimhit_flags
 * are detections, the others only go to the log.
 * The angles are the ones in the commands, silent aim and no
 * spread never move the screen. */
enum {
	AIMHIT_SHOT,   /* Silent or no spread: only the command of the shot has another angle. */
	AIMHIT_HOLD,   /* Silent: the angle jumps when the attack starts and when it ends. */
	AIMHIT_TARGET, /* Normal: the angle jumps onto a new target, on the screen too. */
	AIMHIT_SHAKE,  /* No spread or silent: the angles go back and forth. */
	AIMHIT_JUMP,   /* Normal: a still aim jumps in the command of the shot. */
	AIMHIT_LEAVE,  /* Limited steps: a still aim turns, shoots and leaves right after. */
	AIMHIT_MAX
};
static const char aimhit_names[AIMHIT_MAX][] = {"ShotReturn", "HoldReturn", "TargetJump", "AimShake", "ShotJump", "ShotLeave"};
static const int aimhit_flags[AIMHIT_MAX] = {AIMBOT_FLAG_SHOT_RETURN, 0, 0, AIMBOT_FLAG_AIM_SHAKE, 0, AIMBOT_FLAG_SHOT_LEAVE};
static int aimhit_last[MAXPLAYERS + 1][AIMHIT_MAX];  /* Last results, one bit each. */
static int aimhit_total[MAXPLAYERS + 1][AIMHIT_MAX]; /* Per map, for the session line. */
static int aimhit_signs[MAXPLAYERS + 1][AIMHIT_MAX];
static int aimhit_index[MAXPLAYERS + 1]; /* Command that hit, -1 once checked. */
static int aimhit_target[MAXPLAYERS + 1];
static float aimhit_time[MAXPLAYERS + 1];
static bool aimhit_new_target[MAXPLAYERS + 1];
static bool aimhit_in_hold[MAXPLAYERS + 1];   /* Something was hit since the attack started. */
static bool aimhit_hold_jump[MAXPLAYERS + 1]; /* The aim jumped when the attack started. */

void lilac_aimbot_reset_client(int client)
{
	aimbot_detection[client] = 0;
	aimbot_timertick[client] = 0;
	aimbot_autoshoot[client] = 0;
	aimbot_smooth_streak[client] = 0;
	aimbot_fire_index[client] = 0;
	aimbot_fire_tick[client] = -1;
	click_length[client] = 0;
	click_row[client] = 0;
	click_slow[client] = 0.0;

	for (int i = 0; i < AIMSTAT_MAX; i++)
		aimbot_stats[client][i] = 0;

	for (int i = 0; i < AIMHIT_MAX; i++) {
		aimhit_last[client][i] = 0;
		aimhit_total[client][i] = 0;
		aimhit_signs[client][i] = 0;
	}

	aimhit_index[client] = -1;
	aimhit_target[client] = 0;
	aimhit_time[client] = 0.0;
	aimhit_in_hold[client] = false;
	aimhit_hold_jump[client] = false;
}

/* Fired before the bullet does damage, inside the same command. */
public void event_weapon_fire(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));

	if (!is_player_valid(client))
		return;

	aimbot_fire_index[client] = playerinfo_index[client];
	aimbot_fire_tick[client] = GetGameTickCount();
}

/* The damage of this event came from a bullet. */
static bool aimbot_is_bullet(Event event)
{
	static const char other[][] = {
		"knife", "grenade", "flashbang",
		"spade", "punch", "frag_", "smoke_", "riflegren", "bazooka", "pschreck", "bomb"
	};
	static const char hl2dm_guns[][] = {"pistol", "357", "smg1", "ar2", "shotgun"};

	if (g_bGame == Engine_Left4Dead || g_bGame == Engine_Left4Dead2)
		return (event.GetInt("type") & AIMBOT_BULLET_DMG) != 0;

	/* The other games only tell the weapon. */
	char wep[64];
	event.GetString("weapon", wep, sizeof(wep));

	if (g_bGame == Engine_HL2DM) {
		/* player_hurt has no weapon there, so it's the one in the hand. */
		int client = GetClientOfUserId(event.GetInt("attacker"));

		if (!wep[0] && is_player_valid(client)) {
			GetClientWeapon(client, wep, sizeof(wep));
			ReplaceString(wep, sizeof(wep), "weapon_", "");
		}

		for (int i = 0; i < sizeof(hl2dm_guns); i++) {
			if (strcmp(wep, hl2dm_guns[i]) == 0)
				return true;
		}

		return false;
	}

	for (int i = 0; i < sizeof(other); i++) {
		if (StrContains(wep, other[i]) != -1)
			return false;
	}

	return wep[0] != '\0';
}

/* The command running now fired. The bullets of CS:S, DoD:S and HL2:DM always
 * hit inside their command, and only the first one of a burst in CS:S has a
 * weapon_fire. In DoD:S a punch has the name of the gun, but not its key. In
 * HL2:DM the key tells the gun from a grenade that explodes later. */
static bool aimbot_fired_now(int client)
{
	if (g_bGame == Engine_DODS)
		return (playerinfo_buttons[client][playerinfo_index[client]] & IN_ATTACK) != 0;

	if (g_bGame == Engine_HL2DM)
		return (playerinfo_buttons[client][playerinfo_index[client]] & (IN_ATTACK | IN_ATTACK2)) != 0;

	return g_bGame == Engine_CSS
		|| (aimbot_fire_tick[client] == GetGameTickCount()
		&& aimbot_fire_index[client] == playerinfo_index[client]);
}

/* m_zombieClass with the numbers of L4D2, 0 in the other games. */
static int aimbot_zombie_class(int client)
{
	if (g_bGame != Engine_Left4Dead && g_bGame != Engine_Left4Dead2)
		return 0;

	int zclass = GetEntProp(client, Prop_Send, "m_zombieClass");

	/* L4D1: 4 is the Witch, 5 the Tank and 6 a survivor. */
	return (g_bGame == Engine_Left4Dead && zclass > L4D2_ZC_HUNTER) ? zclass + 3 : zclass;
}

/* player_hurt and infected_hurt. */
public void event_bullet_hit(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("attacker"));

	if (!icvar[CVAR_ENABLE] || !icvar[CVAR_AIMBOT]
		|| !is_player_valid(client)
		|| !aimbot_is_bullet(event)
		|| !aimbot_fired_now(client)
		|| aimhit_index[client] == playerinfo_index[client]) /* Only the first hit of a shot. */
		return;

	int target;

	if (strcmp(name, "player_hurt") == 0) {
		target = GetClientOfUserId(event.GetInt("userid"));

		if (!is_player_valid(target) || !lilac_is_enemy(client, target))
			return;
	}
	else {
		target = event.GetInt("entityid");
	}

	aimhit_new_target[client] = target != aimhit_target[client]
		|| GetGameTime() - aimhit_time[client] > 1.0;
	aimhit_target[client] = target;
	aimhit_time[client] = GetGameTime();
	aimhit_index[client] = playerinfo_index[client];
	aimhit_in_hold[client] = true;
}

/* Runs on every command. */
static void aimbot_count_clicks(int client)
{
	if (playerinfo_buttons[client][playerinfo_index[client]] & IN_ATTACK) {
		click_length[client]++;
		return;
	}

	if (!click_length[client])
		return;

	click_row[client] = (click_length[client] == 1) ? click_row[client] + 1 : 0;

	/* Autoshoot is always one command, so these clicks are from the hand. */
	if (click_length[client] == 2 || click_length[client] == 3)
		click_slow[client] += (float(click_length[client] - 2) - click_slow[client]) * 0.05;

	click_length[client] = 0;
}

/* That many kills in a row, all with a click of one command, are not from a
 * hand. Below 60 tick a quick click also fits in one command: at most 30% of
 * them when the hand is seen to be slow, up to 80% for the fastest hands. */
static bool aimbot_is_autoshoot(int client, int kills)
{
	if (tick_rate >= 60 || click_row[client] >= 60)
		return kills > 1;

	return kills >= (click_slow[client] > 0.2 ? 8 : 42);
}

/* Runs on every command and looks at a hit two commands later, since the signs
 * need to know where the aim goes next. */
void lilac_aimbot_check_hits(int client)
{
	int now = playerinfo_index[client];
	int last = wrap_index(now - 1);
	int before = wrap_index(now - 2);

	bool hold_jumped = aimhit_hold_jump[client];

	aimbot_count_clicks(client);

	/* The attack starts now. */
	if ((playerinfo_buttons[client][now] & IN_ATTACK) && !(playerinfo_buttons[client][last] & IN_ATTACK))
		aimhit_hold_jump[client] = aimbot_starts_jump(client, now);

	bool hit = aimhit_index[client] == before;
	bool released = aimhit_in_hold[client]
		&& (playerinfo_buttons[client][before] & IN_ATTACK)
		&& !(playerinfo_buttons[client][last] & IN_ATTACK);

	if (!hit && !released)
		return;

	/* The game can turn the view of a player by itself. */
	bool moved = GetGameTime() - playerinfo_time_teleported[client] < 1.0;

	/* Lost packets can fake a jump, but not an aim that comes back. */
	bool trusted = !moved && !lilac_network_vetoed(client);

	bool new_target = hit && trusted && aimhit_new_target[client];

	/* Not for common infected, the limits come from players. */
	bool new_player = new_target && aimhit_target[client] <= MaxClients;

	if (hit) {
		aimhit_index[client] = -1;

		if (!moved) {
			aimbot_add_hit(client, AIMHIT_SHOT, aimbot_shot_returns(client, before, 1)
				|| aimbot_shot_returns(client, before, 2));
			aimbot_add_hit(client, AIMHIT_SHAKE, aimbot_shakes(client, before));
		}

		if (new_player)
			aimbot_add_hit(client, AIMHIT_LEAVE, aimbot_shot_leaves(client, before));
	}

	/* The other signs are only for the log. */
	if (!(icvar[CVAR_TELEMETRY] & TELEMETRY_AIMBOT))
		return;

	if (new_target) {
		float jump = aimbot_target_jump(client, before);

		if (jump >= 0.0)
			aimbot_add_hit(client, AIMHIT_TARGET, jump > 0.0);

		if (new_player)
			aimbot_add_hit(client, AIMHIT_JUMP, aimbot_shot_jumps(client, before));

		aimbot_log_target(client, before, jump);
	}

	if (released) {
		aimhit_in_hold[client] = false;

		if (trusted) {
			float away = aimbot_step(client, last);

			aimbot_add_hit(client, AIMHIT_HOLD, hold_jumped
				&& away > 0.5 && away > aimbot_step(client, now) * 5.0);
		}
	}
}

/* How much the aim moved in this command. */
static float aimbot_step(int client, int ind)
{
	return angle_delta_true(playerinfo_angles[client][wrap_index(ind - 1)], playerinfo_angles[client][ind]);
}

/* The aim jumps in this command, after being calm in the three before it. */
static bool aimbot_starts_jump(int client, int ind)
{
	float step = aimbot_step(client, ind);

	if (step <= 0.5)
		return false;

	for (int i = 1; i <= 3; i++) {
		if (step <= aimbot_step(client, wrap_index(ind - i)) * 5.0)
			return false;
	}

	return true;
}

/* Only the shot has another angle. "around" is how many commands before and
 * after the shot are compared. */
static bool aimbot_shot_returns(int client, int shot, int around)
{
	int start = wrap_index(shot - around);
	float back = angle_delta(playerinfo_angles[client][start],
		playerinfo_angles[client][wrap_index(shot + around)]);
	float away = 0.0;

	/* Some cheats go even farther right after the shot. */
	for (int i = 0; i < around; i++) {
		float dist = angle_delta(playerinfo_angles[client][start],
			playerinfo_angles[client][wrap_index(shot + i)]);

		if (dist > away)
			away = dist;
	}

	return back < 10.0 && away > 0.5 && away > back * 5.0;
}

/* The aim didn't move in this command and the four before it. */
static bool aimbot_is_still(int client, int ind)
{
	for (int i = 0; i < 5; i++) {
		if (aimbot_step(client, wrap_index(ind - i)) > 0.1)
			return false;
	}

	return true;
}

/* A still aim jumps in the command of the shot, and stays there. */
static bool aimbot_shot_jumps(int client, int shot)
{
	float step = aimbot_step(client, shot);

	return step >= 0.5 && aimbot_step(client, wrap_index(shot + 1)) <= step * 0.2
		&& aimbot_is_still(client, wrap_index(shot - 1));
}

/* A still aim makes a short turn, shoots, and leaves in the next command.
 * Cheats with a limit of degrees per command do this. With no spread the aim
 * also moves a little in the shot. */
static bool aimbot_shot_leaves(int client, int shot)
{
	float step = aimbot_step(client, shot);
	float away = aimbot_step(client, wrap_index(shot + 1));

	if (step > 2.0 || away < 2.0 || away < step * 2.0)
		return false;

	float turned = 0.0;
	int ind = wrap_index(shot - 1);

	for (int i = 0; i < 6 && aimbot_step(client, ind) > 0.1; i++) {
		turned += aimbot_step(client, ind);
		ind = wrap_index(ind - 1);
	}

	return turned >= 0.5 && aimbot_is_still(client, ind);
}

/* The angles sent to the server turn back in almost every command. No spread
 * and silent aim do this, the screen doesn't move. No hand is that fast at 100
 * tick, but at 30 tick one that shakes 8 times a second can look the same. */
static bool aimbot_shakes(int client, int shot)
{
	float walked = 0.0;
	float direct = 0.0;

	/* Two steps against the straight line between them. */
	for (int i = 0; i < 7; i++) {
		int ind = wrap_index(shot - i);
		int previous = wrap_index(ind - 1);

		walked += aimbot_step(client, ind) + aimbot_step(client, previous);
		direct += angle_delta_true(playerinfo_angles[client][wrap_index(ind - 2)],
			playerinfo_angles[client][ind]);
	}

	/* At least half a degree per step. */
	return walked > 7.0 && direct < walked * 0.65;
}

/* Degrees of the jump when the aim got to the target in one step, from calm to
 * calm. No hand can do that. 0 without a jump, -1 when the game of the player
 * runs too slow to tell. */
static float aimbot_target_jump(int client, int shot)
{
	float last[3]; /* Last steps, the newest first. */
	float jump = 0.0;
	float found = 0.0;
	int count = 0, still = 0, repeated = 0, moves = 0;
	int ticks = time_to_ticks(0.35);

	for (int i = -ticks; i <= 1; i++) {
		int ind = wrap_index(shot + i);
		float step = aimbot_step(client, ind);

		/* A slow game sends the same view in many commands. */
		if (step < 0.001) {
			still++;
			continue;
		}

		if (still >= 5) {
			if (jump > found)
				found = jump;

			/* The view really stopped, that is calm enough. */
			jump = 0.0;
			last[0] = last[1] = last[2] = 0.0;
			count = 3;
		}
		else if (count) {
			repeated += still;
		}

		still = 0;
		moves++;

		if (jump > step * 5.0 && jump > found)
			found = jump;

		jump = (count >= 3 && step >= 1.0 && step >= last[0] * 5.0
			&& step >= last[1] * 5.0 && step >= last[2] * 5.0) ? step : 0.0;

		last[2] = last[1];
		last[1] = last[0];
		last[0] = step;
		count++;
	}

	if (moves > 3 && float(repeated) > float(moves) * 1.2)
		return -1.0;

	return (jump > found) ? jump : found;
}

/* One line for each new player that is hit, with the angles sent
 * before it. They will show the limits for a check of the normal aimbot.
 * shortcut: every target is logged, remove it once the limits are known. */
static void aimbot_log_target(int client, int shot, float jump)
{
	int target = aimhit_target[client];

	/* Not for common infected and Witches, they aren't players. */
	if (target > MaxClients || !is_player_valid(target))
		return;

	float eye[3], pos[3], ideal[3];
	char sSteps[512], sOff[512], sPart[16], sMessage[1280];

	GetClientEyePosition(client, eye);
	GetClientEyePosition(target, pos);
	aim_at_point(eye, pos, ideal);

	for (int i = -time_to_ticks(0.5); i <= 1; i++) {
		int ind = wrap_index(shot + i);

		FormatEx(sPart, sizeof(sPart), " %.2f", aimbot_step(client, ind));
		StrCat(sSteps, sizeof(sSteps), sPart);
		FormatEx(sPart, sizeof(sPart), " %.1f",
			angle_delta_true(playerinfo_angles[client][ind], ideal));
		StrCat(sOff, sizeof(sOff), sPart);
	}

	int zclass = aimbot_zombie_class(target);

	FormatEx(sMessage, sizeof(sMessage),
		"target: %s | Distance: %.0f | Jump: %.1f | ServerTick: %d | Steps:%s | Off:%s",
		(1 <= zclass <= 8) ? inf_dmg_class_name[zclass] : "Player",
		GetVectorDistance(eye, pos), jump, GetGameTickCount(), sSteps, sOff);

	lilac_log_aimbot_shot(client, sMessage);
}

static void aimbot_add_hit(int client, int sign, bool found)
{
	aimhit_total[client][sign]++;
	aimhit_last[client][sign] = (aimhit_last[client][sign] << 1) & ((1 << AIMBOT_HITS_WINDOW) - 1);

	if (!found)
		return;

	aimhit_signs[client][sign]++;
	aimhit_last[client][sign] |= 1;

	int count = 0;
	for (int bits = aimhit_last[client][sign]; bits; bits &= bits - 1)
		count++;

	if (count < AIMBOT_HITS_LIMIT)
		return;

	aimhit_last[client][sign] = 0;

	char sMessage[256];
	FormatEx(sMessage, sizeof(sMessage),
		"hits: %s in %d of the last %d | Map total: %d of %d | ServerTick: %d | DemoTick: %d",
		aimhit_names[sign], count, AIMBOT_HITS_WINDOW,
		aimhit_signs[client][sign], aimhit_total[client][sign],
		GetGameTickCount(), lilac_demo_tick());

	lilac_log_aimbot_shot(client, sMessage);

	/* No veto: lost packets can't make the aim come back, and ShotLeave was
	 * not taken with a bad connection. */
	if (aimhit_flags[sign])
		lilac_detected_aimbot(client, 0.0, 0.0, aimhit_flags[sign], false, sign);
}

int lilac_aimbot_get_client_detections(int client)
{
	return aimbot_detection[client];
}

public Action event_player_death(Event event, const char[] name, bool dontBroadcast)
{
	char wep[64];
	int attackerid;
	int victimid;
	int client;
	
	if (!icvar[CVAR_ENABLE])
		return Plugin_Continue;
	
	attackerid = GetEventInt(event, "attacker", -1);
	victimid = GetEventInt(event, "userid", -1);
	client = GetClientOfUserId(victimid);
	
	if (!is_player_valid(client))
		return Plugin_Continue;

	/* This prevents running multiple aimbot checks on the same tick.
	 * This can happen with explosives, like some projectiles.
	 * This variable gets set in the "shared event" function. */
	int attacker_client = GetClientOfUserId(attackerid);
	if (is_player_valid(attacker_client) && aimbot_timertick[attacker_client] == GetGameTickCount())
		return Plugin_Continue;

	/* Ignore kills performed with grenades. */
	GetEventString(event, "weapon", wep, sizeof(wep));
	if (strcmp(wep, "hegrenade") == 0)
		return Plugin_Continue;
	
	char info[256];

	if (icvar[CVAR_TELEMETRY] & TELEMETRY_AIMBOT) {
		int zclass = aimbot_zombie_class(client);
		int hitgroup = HasEntProp(client, Prop_Data, "m_LastHitGroup")
			? GetEntProp(client, Prop_Data, "m_LastHitGroup") : -1;

		FormatEx(info, sizeof(info),
			"Victim: %s | Weapon: %s | Headshot: %d | HitGroup: %d | ServerTick: %d | DemoTick: %d",
			(1 <= zclass <= 8) ? inf_dmg_class_name[zclass] : "Player", wep,
			event.GetBool("headshot"), hitgroup,
			GetGameTickCount(), lilac_demo_tick());
	}

	event_death_shared(attackerid, attacker_client, client, aimbot_is_bullet(event), info);

	return Plugin_Continue;
}

static void event_death_shared(int userid, int client, int victim, bool bullet, const char[] info)
{
	DataPack pack;
	float killpos[3], deathpos[3];

	if (client == victim
		|| !is_player_valid(client)
		/* || !is_player_valid(victim) Already checked. */
		|| IsFakeClient(client)
		|| !IsPlayerAlive(client)
		|| playerinfo_banned_flags[client][CHEAT_AIMBOT]
		|| GetClientTime(client) < 10.1)
		return;

	if (icvar[CVAR_AIMLOCK_LIGHT])
		lilac_aimlock_light_test(client);

	if (!icvar[CVAR_AIMBOT])
		return;

	/* Prevent multiple aimbot timer checks on the same tick. */
	aimbot_timertick[client] = GetGameTickCount();
	aimbot_stats[client][AIMSTAT_KILLS]++;

	bool exact = aimbot_is_bullet_kill(client, victim, bullet);

	if (!exact && g_bGame == Engine_Left4Dead2)
		return;

	GetClientEyePosition(client, killpos);
	GetClientEyePosition(victim, deathpos);

	/* This command fired the bullet. When it isn't exact, the shot is searched
	 * by time, and this one is used if nothing is found. */
	int shotindex = playerinfo_index[client];

	/* Don't detect the same shot twice. */
	if (exact)
		playerinfo_actions[client][shotindex] = 0;

	/* Nobody aims at the victim of a grenade or fire, unless a bullet hit the
	 * same victim just before. */
	bool aimed = bullet || (aimhit_target[client] == victim
		&& GetGameTime() - aimhit_time[client] < 2.0);

	CreateDataTimer(0.5, timer_check_aimbot, pack);
	pack.WriteCell(userid);
	pack.WriteCell(!aimed || GetVectorDistance(killpos, deathpos) < 350.0); /* Skip the snap test. */
	pack.WriteCell(exact);
	pack.WriteCell(shotindex);
	pack.WriteFloat(playerinfo_time_usercmd[client][shotindex]);
	pack.WriteFloat(killpos[0]);
	pack.WriteFloat(killpos[1]);
	pack.WriteFloat(killpos[2]);
	pack.WriteFloat(deathpos[0]);
	pack.WriteFloat(deathpos[1]);
	pack.WriteFloat(deathpos[2]);
	pack.WriteString(info);
}

/* True when the command running now fired the bullet that killed. */
static bool aimbot_is_bullet_kill(int client, int victim, bool bullet)
{
	int zclass = aimbot_zombie_class(victim);

	/* Fire, explosions and melee have no aim to check. The death of a Tank or
	 * a survivor can come after an animation, long after the shot. */
	if (zclass >= L4D2_ZC_TANK || !bullet) {
		aimbot_stats[client][AIMSTAT_SKIPPED]++;
		return false;
	}

	if (!aimbot_fired_now(client)) {
		aimbot_stats[client][AIMSTAT_NO_SHOT]++;
		return false;
	}

	return true;
}

public Action timer_check_aimbot(Handle timer, DataPack pack)
{
    float killpos[3], deathpos[3];
    bool skip_autoshoot = false;
    bool skip_repeat = false;
    char info[256];

    pack.Reset();
    int client = GetClientOfUserId(pack.ReadCell());
    bool skip_snap = pack.ReadCell();
    bool exact = pack.ReadCell();
    int shotindex = pack.ReadCell();
    float shot_time = pack.ReadFloat();
    killpos[0] = pack.ReadFloat();
    killpos[1] = pack.ReadFloat();
    killpos[2] = pack.ReadFloat();
    deathpos[0] = pack.ReadFloat();
    deathpos[1] = pack.ReadFloat();
    deathpos[2] = pack.ReadFloat();
    pack.ReadString(info, sizeof(info));

    /* Killer may have left the game, cancel. */
    if (!is_player_valid(client))
        return Plugin_Continue;

    if (!exact) {
        shotindex = aimbot_search_shot(client, shotindex, skip_autoshoot, skip_repeat);
    }
    else if (playerinfo_time_usercmd[client][shotindex] != shot_time) {
        /* The history was written over since the kill. */
        aimbot_stats[client][AIMSTAT_NO_SHOT]++;
        return Plugin_Continue;
    }

    AimCheck check;
    aimbot_check_shot(client, shotindex, killpos, deathpos,
        skip_snap, skip_autoshoot, skip_repeat, check);

    if (!check.hit && !check.flags)
        return Plugin_Continue;

    /* Lost packets can fake a snap, but not an aim that goes back right
     * after the shot. */
    bool net_vetoed = !(check.flags & AIMBOT_FLAG_REPEAT) && lilac_network_vetoed(client);

    aimbot_log_kill(client, check, net_vetoed, GetVectorDistance(killpos, deathpos), info);

    if (check.hit)
        lilac_detected_aimbot(client, check.delta, check.total, check.flags, net_vetoed);

    return Plugin_Continue;
}

/* Locate when the shot was fired, by time. */
static int aimbot_search_shot(int client, int fallback, bool &skip_autoshoot, bool &skip_repeat)
{
    int ind = playerinfo_index[client];
    for (int i = 0; i < CMD_LENGTH - time_to_ticks(0.5 + 0.5 + 0.1); i++) {
        ind = wrap_index(ind - 1);

        if (GetGameTime() - playerinfo_time_usercmd[client][ind] < 0.3)
            continue;

        if (GetGameTime() - playerinfo_time_usercmd[client][ind] > 2.0)
            break;

        if ((playerinfo_actions[client][ind] & ACTION_SHOT)) {
            /* Don't detect the same shot twice. */
            playerinfo_actions[client][ind] = 0;
            return ind;
        }
    }

    /* Shot not found, use fallback. */
    if (playerinfo_index[client] == fallback) {
        skip_autoshoot = true;
        skip_repeat = true;
    }

    return fallback;
}

/* Runs the aim tests on one shot. */
static void aimbot_check_shot(int client, int shotindex,
    const float killpos[3], const float deathpos[3],
    bool skip_snap, bool skip_autoshoot, bool skip_repeat, AimCheck result)
{
    int ind;
    int detected = 0;
    int weak = 0; /* Alone, these only count from the second kill in a row. */
    float delta = 0.0;
    float tdelta = 0.0;
    float total_delta = 0.0;
    float aimdist, laimdist;
    float ideal[3], ang[3], lang[3];
    int total_analysis_ticks = 0;
    int converge_ticks = 0;

    int   sm_n = 0;
    int   sm_jerk_count = 0;
    float sm_sum = 0.0;
    float sm_sq  = 0.0;
    float sm_total_jerk = 0.0;
    float sm_last_tdelta = -1.0;
    float sm_total_delta = 0.0;

    /* Declared at function scope so bypass telemetry can access them
     * without recomputing inside the smooth block. */
    float sm_cv = 99.0;
    float sm_avg_jerk = 0.0;

    result.final_dist = -1.0;

    if (skip_snap)
        skip_repeat = true;

    float timeDiff = playerinfo_time_usercmd[client][shotindex] - playerinfo_time_teleported[client];
    if (-0.1 < timeDiff && timeDiff < 0.5 + 0.1)
        skip_snap = true;

    if (skip_snap)
        skip_repeat = true;

    /* Aimsnap and total delta test. */
    if (skip_snap == false) {
        aim_at_point(killpos, deathpos, ideal);

        ind = shotindex;
        float tick_scale = GetTickInterval() / (1.0 / 30.0);
        float min_total_delta = 4.0 * tick_scale;
        float min_tdelta = 0.1 * tick_scale;

        /* Check angle history 0.5 seconds prior to a shot. */
        for (int i = 0; i < time_to_ticks(0.5); i++) {
            ind = wrap_index(ind - 1);

            /* We're looking back further than 0.5 seconds prior to the shot, abort. */
            if (playerinfo_time_usercmd[client][shotindex] - playerinfo_time_usercmd[client][ind] > 0.5)
                break;

            laimdist = angle_delta(playerinfo_angles[client][ind], ideal);
            get_player_log_angles(client, ind, false, ang);

            /* Skip first iteration as we need angle deltas. */
            if (i) {
                tdelta = angle_delta(lang, ang);

                /* Store largest delta. */
                if (tdelta > delta)
                    delta = tdelta;

                total_delta += tdelta;

                if (aimdist < laimdist * 0.2 && tdelta > 10.0)
                    detected |= AIMBOT_FLAG_SNAP;

                if (aimdist < laimdist * 0.1 && tdelta > 5.0)
                    detected |= AIMBOT_FLAG_SNAP2;

                total_analysis_ticks++;

                /* Count ticks converging toward ideal — used for pre/post bypass ratio. */
                if (laimdist > aimdist)
                    converge_ticks++;

                if (laimdist > aimdist && tdelta > min_tdelta) {
                    sm_sum += tdelta;
                    sm_sq  += tdelta * tdelta;
                    sm_total_delta += tdelta;

                    if (sm_last_tdelta >= 0.0) {
                        sm_total_jerk += FloatAbs(tdelta - sm_last_tdelta);
                        sm_jerk_count++;
                    }
                    sm_last_tdelta = tdelta;
                    sm_n++;
                } else {
                    sm_last_tdelta = -1.0;
                }
            }

            lang = ang;
            aimdist = laimdist;
        }

        /* Calculated once here — used by both smooth block and bypass telemetry below. */
        float final_dist = angle_delta(playerinfo_angles[client][shotindex], ideal);
        result.final_dist = final_dist;

        /* The aim can also jump in the command of the shot. A hand already
         * moves in the command before it. */
        ind = wrap_index(shotindex - 1);
        aimdist = angle_delta(playerinfo_angles[client][ind], ideal);
        tdelta = angle_delta(playerinfo_angles[client][ind], playerinfo_angles[client][shotindex]);

        if (tdelta > delta)
            delta = tdelta;

        if (aimbot_step(client, ind) < tdelta * 0.5) {
            if (final_dist < aimdist * 0.2 && tdelta > 10.0)
                detected |= AIMBOT_FLAG_SNAP;

            if (final_dist < aimdist * 0.1 && tdelta > 5.0)
                detected |= AIMBOT_FLAG_SNAP2;
        }

        /* Smooth aimbot mathematical validation. */
        if (sm_n >= 5 && sm_jerk_count >= 3 && sm_total_delta >= min_total_delta) {
            float sm_mean = sm_sum / float(sm_n);
            float sm_var  = (sm_sq / float(sm_n)) - (sm_mean * sm_mean);
            sm_cv       = (sm_mean > 0.0) ? (SquareRoot(FloatAbs(sm_var)) / sm_mean) : 99.0;
            sm_avg_jerk = sm_total_jerk / float(sm_jerk_count);

            /* Log telemetry to a separate file for threshold calibration. */
            if (sm_cv < 0.28 && sm_avg_jerk < 0.04)
                lilac_log_smooth_telemetry(client, sm_n, sm_cv, sm_avg_jerk, sm_total_delta, final_dist);

            if (sm_cv < 0.20 && sm_avg_jerk < 0.022 && final_dist < 5.0)
                weak |= AIMBOT_FLAG_SMOOTH;
        }

        int post_converge_ticks = 0;
        int post_total_ticks    = 0;
        {
            float post_laimdist = final_dist;
            float post_aimdist;

            int post_ind = shotindex;

            for (int i = 0; i < time_to_ticks(0.3); i++) {
                post_ind = wrap_index(post_ind + 1);

                /* Don't read past the current tick. */
                if (post_ind == playerinfo_index[client])
                    break;

                /* Stop if we've moved more than 0.3s forward from the shot. */
                if (playerinfo_time_usercmd[client][post_ind] - playerinfo_time_usercmd[client][shotindex] > 0.3)
                    break;

                /* Uninitialized slot — stop. */
                if (playerinfo_time_usercmd[client][post_ind] == 0.0)
                    break;

                post_aimdist = angle_delta(playerinfo_angles[client][post_ind], ideal);

                if (post_laimdist > post_aimdist)
                    post_converge_ticks++;

                post_total_ticks++;
                post_laimdist = post_aimdist;
            }
        }

        /* Bypass telemetry — log only, no detection yet. */
        if (final_dist < 5.0
            && total_analysis_ticks >= time_to_ticks(0.2)
            && post_total_ticks >= time_to_ticks(0.1))
        {
            float pre_ratio  = float(converge_ticks)      / float(total_analysis_ticks);
            float post_ratio = float(post_converge_ticks) / float(post_total_ticks);

            lilac_log_smooth_telemetry(client, sm_n, sm_cv, sm_avg_jerk, sm_total_delta, final_dist,
                pre_ratio, post_ratio);
        }

        float jitter_threshold = 3.5 * tick_scale;
        if (total_analysis_ticks >= time_to_ticks(0.25)
            && total_delta / float(total_analysis_ticks) > jitter_threshold
            && final_dist < 5.0)
            weak |= AIMBOT_FLAG_JITTER;

        if (!weak)
            aimbot_smooth_streak[client] = 0;
        else if (detected || ++aimbot_smooth_streak[client] > 1)
            detected |= weak;
    }

    /* Angle-repeat test: only the command of the shot is on the target. */
    if (skip_repeat == false) {
        float shot_ang_c[3], pre2[3], pre3[3];
        get_player_log_angles(client, wrap_index(shotindex - 1), false, ang);
        get_player_log_angles(client, shotindex, false, shot_ang_c);
        float shot_dev = angle_delta(ang, shot_ang_c);

        if (aimbot_shot_returns(client, shotindex, 1))
            detected |= AIMBOT_FLAG_REPEAT;

        /* A jump on the shot itself, after a calm aim. It counts as a snap:
         * the return isn't checked, and lost packets can cause it. */
        get_player_log_angles(client, wrap_index(shotindex - 2), false, pre2);
        get_player_log_angles(client, wrap_index(shotindex - 3), false, pre3);
        float pre_spread = (angle_delta(ang, pre2) + angle_delta(pre2, pre3)) * 0.5;

        if (pre_spread < 2.5 && shot_dev > 12.0 && result.final_dist < 5.0)
            detected |= AIMBOT_FLAG_SNAP;
    }

    /* Autoshoot test. */
    if (skip_autoshoot == false && icvar[CVAR_AIMBOT_AUTOSHOOT]) {
        int tmp = 0;
        ind = wrap_index(shotindex + 2);
        for (int i = 0; i < 5; i++) {
            ind = wrap_index(ind);

            if ((playerinfo_buttons[client][ind] & IN_ATTACK))
                tmp++;

            ind = wrap_index(ind - 1);
        }

        if (tmp == 1) {
            weak |= AIMBOT_FLAG_AUTOSHOOT;

            if (detected || aimbot_is_autoshoot(client, ++aimbot_autoshoot[client]))
                detected |= AIMBOT_FLAG_AUTOSHOOT;
        }
        else if (tmp == 2 && detected) {
            detected |= AIMBOT_FLAG_AUTOSHOOT;
        }
        else {
            aimbot_autoshoot[client] = 0;
        }
    }

    result.hit = detected || total_delta > AIMBOT_MAX_TOTAL_DELTA;
    result.flags = detected | weak;
    result.delta = delta;
    result.total = total_delta;
}

static void aimbot_log_kill(int client, AimCheck check, bool net_vetoed, float distance, const char[] info)
{
    char sFlags[128], sMessage[512];

    aimbot_stats[client][!check.hit ? AIMSTAT_NOT_COUNTED : (net_vetoed ? AIMSTAT_VETOED : AIMSTAT_DETECTED)]++;

    aimbot_flag_names(check.flags, check.total, sFlags, sizeof(sFlags));
    FormatEx(sMessage, sizeof(sMessage),
        "kill: %s | Distance: %.0f | %s:%s (Delta %.0f, Total %.0f, Final %.1f)",
        info, distance,
        !check.hit ? "not counted" : (net_vetoed ? "vetoed" : "detection"),
        sFlags, check.delta, check.total, check.final_dist);

    lilac_log_aimbot_shot(client, sMessage);
}

static void aimbot_flag_names(int flags, float td, char[] buffer, int maxlen)
{
    FormatEx(buffer, maxlen, "%s%s%s%s%s%s%s%s%s%s",
            ((flags & AIMBOT_FLAG_SNAP)      ? " Aim-Snap"        : ""),
            ((flags & AIMBOT_FLAG_SNAP2)     ? " Aim-Snap2"       : ""),
            ((flags & AIMBOT_FLAG_AUTOSHOOT) ? " Autoshoot"       : ""),
            ((flags & AIMBOT_FLAG_REPEAT)    ? " Angle-Repeat"    : ""),
            ((flags & AIMBOT_FLAG_SMOOTH)    ? " Smooth-Converge" : ""),
            ((flags & AIMBOT_FLAG_JITTER)    ? " Jitter"          : ""),
            ((flags & AIMBOT_FLAG_SHOT_RETURN) ? " Shot-Return"   : ""),
            ((flags & AIMBOT_FLAG_AIM_SHAKE)   ? " Aim-Shake"     : ""),
            ((flags & AIMBOT_FLAG_SHOT_LEAVE)  ? " Shot-Leave"    : ""),
            ((td > AIMBOT_MAX_TOTAL_DELTA)   ? " Total-Delta"     : ""));
}

/* One line per player and map, normal players included. */
void lilac_aimbot_log_session(int client)
{
    if (!aimbot_stats[client][AIMSTAT_KILLS] && !aimhit_total[client][AIMHIT_SHOT])
        return;

    char sMessage[512];
    FormatEx(sMessage, sizeof(sMessage),
        "session: Kills: %d | Skipped: %d | ShotNotFound: %d | Detections: %d | Vetoed: %d | NotCounted: %d | ShotReturn: %d of %d | HoldReturn: %d of %d | TargetJump: %d of %d | AimShake: %d of %d | ShotJump: %d of %d | ShotLeave: %d of %d",
        aimbot_stats[client][AIMSTAT_KILLS], aimbot_stats[client][AIMSTAT_SKIPPED],
        aimbot_stats[client][AIMSTAT_NO_SHOT], aimbot_stats[client][AIMSTAT_DETECTED],
        aimbot_stats[client][AIMSTAT_VETOED], aimbot_stats[client][AIMSTAT_NOT_COUNTED],
        aimhit_signs[client][AIMHIT_SHOT], aimhit_total[client][AIMHIT_SHOT],
        aimhit_signs[client][AIMHIT_HOLD], aimhit_total[client][AIMHIT_HOLD],
        aimhit_signs[client][AIMHIT_TARGET], aimhit_total[client][AIMHIT_TARGET],
        aimhit_signs[client][AIMHIT_SHAKE], aimhit_total[client][AIMHIT_SHAKE],
        aimhit_signs[client][AIMHIT_JUMP], aimhit_total[client][AIMHIT_JUMP],
        aimhit_signs[client][AIMHIT_LEAVE], aimhit_total[client][AIMHIT_LEAVE]);

    lilac_log_aimbot_shot(client, sMessage);
    aimbot_stats[client][AIMSTAT_KILLS] = 0;
    aimhit_total[client][AIMHIT_SHOT] = 0;
}

/* sign: the AIMHIT_ that was found, -1 for a kill. */
static void lilac_detected_aimbot(int client, float delta, float td, int flags, bool net_vetoed, int sign = -1)
{
    if (playerinfo_banned_flags[client][CHEAT_AIMBOT])
        return;

    if (lilac_forward_allow_cheat_detection(client, CHEAT_AIMBOT) == false)
        return;

    char sNet[256];
    sNet[0] = '\0';

    if (net_vetoed) {
        char sNetData[192];
        lilac_network_format(client, sNetData, sizeof(sNetData));
        Format(sNet, sizeof(sNet), " | NETWORK VETO {%s}", sNetData);
    }
    else {
        aimbot_detection[client]++;
    }

    char sDetails[512], sFlags[128], sSize[64];
    aimbot_flag_names(flags, td, sFlags, sizeof(sFlags));

    if (sign == -1)
        FormatEx(sSize, sizeof(sSize), "Delta: %.0f | TotalDelta: %.0f", delta, td);
    else
        FormatEx(sSize, sizeof(sSize), "Hits: %d of %d", aimhit_signs[client][sign], aimhit_total[client][sign]);

    Format(sDetails, sizeof(sDetails),
            "Detection: %d | %s | Detected:%s%s",
            aimbot_detection[client], sSize, sFlags, sNet);

    lilac_save_player_details(client, sDetails);

    /* Vetoed: log the evidence and the reason, then stop.
    * No counter increment, no forward, no database entry, no ban. */
    if (net_vetoed) {
        if (icvar[CVAR_LOG])
            lilac_log_client(client, LOG_EXTRA_ALL,
                "triggered an aimbot detection that was vetoed by network conditions (%s).", sDetails);

        return;
    }

    CreateTimer(600.0, timer_decrement_aimbot, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);

    lilac_forward_client_cheat(client, CHEAT_AIMBOT);

    /* Don't log the first detection. */
    if (aimbot_detection[client] < 2)
        return;

    lilac_discord_report(client, CHEAT_AIMBOT, DISCORD_SUSPECT);

    if (icvar[CVAR_CHEAT_WARN])
        lilac_warn_admins(client, CHEAT_AIMBOT, aimbot_detection[client]);

    if (icvar[CVAR_LOG])
        lilac_log_client(client, LOG_EXTRA_ALL,
            "is suspected of using an aimbot (%s).", sDetails);
    database_log(client, "aimbot", aimbot_detection[client], float(flags), td);

    if (aimbot_detection[client] >= icvar[CVAR_AIMBOT]
        && icvar[CVAR_AIMBOT] >= AIMBOT_BAN_MIN) {

        if (icvar[CVAR_LOG])
            lilac_log_client(client, LOG_EXTRA_BAN,
                "%s for Aimbot.", LILAC_BANNED_TEXT(CHEAT_AIMBOT));
        database_log(client, "aimbot", DATABASE_BAN);

        playerinfo_banned_flags[client][CHEAT_AIMBOT] = true;
        lilac_ban_client(client, CHEAT_AIMBOT);
    }
}

public Action timer_decrement_aimbot(Handle timer, int userid)
{
	int client = GetClientOfUserId(userid);

	if (!is_player_valid(client))
		return Plugin_Continue;

	if (aimbot_detection[client] > 0)
		aimbot_detection[client]--;

	return Plugin_Continue;
}

int wrap_index(int ind) {
    if (ind < 0)
        return ind + CMD_LENGTH;
    if (ind >= CMD_LENGTH)
        return ind - CMD_LENGTH;
    return ind;
}
