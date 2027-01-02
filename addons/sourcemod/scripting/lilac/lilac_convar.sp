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


static int query_failed[MAXPLAYERS + 1];
static bool query_missing[MAXPLAYERS + 1]; /* No answer to a ConVar since the last round. */

/* Games where a rule is checked, one bit per engine. The normal value of a
 * ConVar can change from one game to another. */
#define GAMES_ALL    -1
#define GAMES_L4D2   (1 << view_as<int>(Engine_Left4Dead2))

/* Structure to store convar validation rules */
enum struct ConvarRule {
	char name[48];
	any expected_value;
	any max_value;
	bool is_minimum;
	bool is_maximum;
	bool is_range;
	bool is_float;
	int games;
}

static ConvarRule convar_rules[] = {
    {"cl_clock_correction",                       1.0,    0.0,   true,  false, false, true,  GAMES_ALL},
    {"cl_cmdrate",                                10,     0,     true,  false, false, false, GAMES_ALL},
    {"cl_fov",                                    75.0,   120.0, false, false, true,  true,  GAMES_L4D2},
    {"cl_leveloverview",                          0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"cl_overdraw_test",                          0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"cl_phys_timescale",                         1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"cl_pitchdown",                              90,     0,     false, true,  false, false, GAMES_ALL},
    {"cl_pitchup",                                90,     0,     false, true,  false, false, GAMES_ALL},
    {"cl_showevents",                             0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"fov_desired",                               75.0,   120.0, false, false, true,  true,  GAMES_L4D2},
    {"host_timescale",                            1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"l4d_bhop",                                  0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"l4d_bhop_autostrafe",                       0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_fillrate",                              0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_fullbright",                            0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_hdr_level",                             2.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_postprocess_enable",                    1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_proxy",                                 0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_queue_mode",                            3.0,    0.0,   false, true,  false, true,  GAMES_ALL},
    {"mat_texture_list",                          0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mat_wireframe",                             0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"mem_force_flush",                           0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"net_blockmsg",                              0,      0,     false, false, false, false, GAMES_ALL},
    {"net_droppackets",                           0,      0,     false, false, false, false, GAMES_ALL},
    {"net_fakejitter",                            0,      0,     false, false, false, false, GAMES_ALL},
    {"net_fakelag",                               0,      0,     false, false, false, false, GAMES_ALL},
    {"net_fakeloss",                              0,      0,     false, false, false, false, GAMES_ALL},
    {"r_aspectratio",                             0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_ClipAreaPortals",                         1,      0,     false, false, false, false, GAMES_ALL},
    {"r_colorstaticprops",                        0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_DispWalkable",                            0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_DrawBeams",                               1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawbrushmodels",                         1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawclipbrushes",                         0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawdecals",                              1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawentities",                            1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawmodelstatsoverlay",                   0,      0,     false, false, false, false, GAMES_ALL},
    {"r_drawopaqueworld",                         1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawothermodels",                         1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawparticles",                           1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawrenderboxes",                         0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_drawtranslucentworld",                    1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_modelwireframedecal",                     0,      0,     false, false, false, false, GAMES_ALL},
    {"r_portalsopenall",                          0,      0,     false, false, false, false, GAMES_ALL},
    {"r_shadowwireframe",                         0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_showenvcubemap",                          0,      0,     false, false, false, false, GAMES_ALL},
    {"r_skybox",                                  1.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"r_visocclusion",                            0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"snd_show",                                  0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"snd_visualize",                             0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"sv_cheats",                                 0.0,    0.0,   false, false, false, true,  GAMES_ALL},
    {"vcollide_wireframe",                        0.0,    0.0,   false, false, false, true,  GAMES_ALL},

    // Protected by sv_cheats, these are the default values of the game.
    {"cl_max_shadow_renderable_dist",             3000.0, 0.0,   false, false, false, true,  GAMES_L4D2},
    {"enable_skeleton_draw",                      0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_enable",                                1.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_enableskybox",                          1.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_end",                                   -1.0,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_hdrcolorscale",                         -1.0,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_override",                              0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"fog_start",                                 -1.0,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_accelerate_adjust_exposure_down",       3.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_bloomamount_rate",                      0.05,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_colcorrection_forceentitiesclientside", 0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_debug_bloom",                           0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_drawwater",                             1.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_exposure_center_region_x",              0.9,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_exposure_center_region_y",              0.85,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_force_bloom",                           0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_hdr_uncapexposure",                     0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_hsv",                                   0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_showframebuffertexture",                0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_stub",                                  0.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_tonemap_algorithm",                     1.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"mat_viewportscale",                         1.0,    0.0,   false, false, false, true,  GAMES_L4D2},
    {"r_flashlightfov",                           53.0,   0.0,   false, false, false, true,  GAMES_L4D2},
    {"r_flashlightmuzzleflashfov",                120.0,  0.0,   false, false, false, true,  GAMES_L4D2},
    {"spec_keep_team_cc",                         1.0,    0.0,   false, false, false, true,  GAMES_L4D2}
};

/* ConVars asked and not answered yet. */
static bool query_waiting[MAXPLAYERS + 1][sizeof(convar_rules)];

void lilac_convar_reset_client(int client)
{
	query_failed[client] = 0;
	query_missing[client] = false;

	for (int i = 0; i < sizeof(convar_rules); i++)
		query_waiting[client][i] = false;
}

public Action timer_query(Handle timer)
{
	static int step = 0;

	if (!icvar[CVAR_ENABLE] || !icvar[CVAR_CONVAR])
		return Plugin_Continue;

	/* sv_cheats recently changed or is set to 1, abort. */
	if (GetTime() < time_sv_cheats || sv_cheats)
		return Plugin_Continue;

	/* Ask a few at a time. With all the answers at once, the game of the
	 * player holds the commands until it can send more data. */
	int batch = (sizeof(convar_rules) + QUERY_STEPS - 1) / QUERY_STEPS;
	int first = step * batch;
	step = (step + 1) % QUERY_STEPS;

	for (int i = 1; i <= MaxClients; i++) {
		if (!is_player_valid(i) || IsFakeClient(i))
			continue;

		/* Player recently joined, wait before querying. */
		if (GetClientTime(i) < 60.0)
			continue;

		/* Don't query already banned players. */
		if (playerinfo_banned_flags[i][CHEAT_CONVAR])
			continue;

		/* One ConVar left without an answer is enough to fail the round. */
		if (first == 0) {
			query_failed[i] = query_missing[i] ? query_failed[i] + 1 : 0;
			query_missing[i] = false;
		}

		if (first == 0 && query_failed[i] >= QUERY_MAX_FAILURES) {
			if (icvar[CVAR_LOG_MISC]) {
				lilac_log_setup_client(i);
				Format(line_buffer, sizeof(line_buffer),
					"%s was kicked for failing to respond to %d queries in %.0f seconds.",
					line_buffer, QUERY_MAX_FAILURES,
					QUERY_TIMER * QUERY_MAX_FAILURES);

				lilac_log(true);

				if (icvar[CVAR_LOG_EXTRA] == 2)
					lilac_log_extra(i);
			}
			database_log(i, "cvar_query_failure", DATABASE_KICK, float(QUERY_MAX_FAILURES), QUERY_TIMER * QUERY_MAX_FAILURES);

			KickClient(i, "[Lilac] %T", "kick_query_failure", i);
			continue;
		}

		for (int rule = first; rule < first + batch && rule < sizeof(convar_rules); rule++) {
			if (!(convar_rules[rule].games & (1 << view_as<int>(g_bGame))))
				continue;

			query_missing[i] |= query_waiting[i][rule];
			query_waiting[i][rule] = true;
			QueryClientConVar(i, convar_rules[rule].name, query_reply, rule);
		}
	}

	return Plugin_Continue;
}

/* Checks a value, and writes what the rule accepts for the reports. */
static bool convar_rule_check(int rule, const char[] text, char[] expected, int maxlen)
{
    float value, low, high;

    /* expected_value/max_value are tagged any: retag them explicitly,
     * otherwise spcomp 1.13 does not compare them as floats
     * (see srcdslab/sm-plugin-lilac#41). */
    if (convar_rules[rule].is_float) {
        value = StringToFloat(text);
        low = view_as<float>(convar_rules[rule].expected_value);
        high = view_as<float>(convar_rules[rule].max_value);
    }
    else {
        value = float(StringToInt(text));
        low = float(view_as<int>(convar_rules[rule].expected_value));
        high = float(view_as<int>(convar_rules[rule].max_value));
    }

    if (convar_rules[rule].is_range) {
        FormatEx(expected, maxlen, "%.1f to %.1f", low, high);
        return value >= low && value <= high;
    }

    if (convar_rules[rule].is_minimum) {
        FormatEx(expected, maxlen, ">= %.1f", low);
        return value >= low;
    }

    if (convar_rules[rule].is_maximum) {
        FormatEx(expected, maxlen, "< %.1f", low);
        return value < low;
    }

    FormatEx(expected, maxlen, "%.2f", low);

    /* Fractions like 0.05 are not exact. */
    return FloatAbs(value - low) < 0.0001;
}

public void query_reply(QueryCookie cookie, int client, ConVarQueryResult result, const char[] cvarName, const char[] cvarValue, int rule)
{
    /* Player NEEDS to answer the query. A ConVar that doesn't exist on
     * this client is a valid answer too. */
    if (result != ConVarQuery_Okay && result != ConVarQuery_NotFound)
        return;

    query_waiting[client][rule] = false;

    if (result == ConVarQuery_NotFound)
        return;

    /* Any response the server may recieve may also be faulty, ignore. */
    if (GetTime() < time_sv_cheats || sv_cheats)
        return;

    /* Already banned. */
    if (playerinfo_banned_flags[client][CHEAT_CONVAR])
        return;

    /* Normalize boolean string values before validation. */
    char normalizedValue[32], expected_text[48];
    strcopy(normalizedValue, sizeof(normalizedValue), cvarValue);
    if (StrEqual(normalizedValue, "true", false))
        strcopy(normalizedValue, sizeof(normalizedValue), "1");
    else if (StrEqual(normalizedValue, "false", false))
        strcopy(normalizedValue, sizeof(normalizedValue), "0");

    if (convar_rule_check(rule, normalizedValue, expected_text, sizeof(expected_text)))
        return;

    if (lilac_forward_allow_cheat_detection(client, CHEAT_CONVAR) == false)
        return;

    char sDetails[512];
    Format(sDetails, sizeof(sDetails), "%s %s", convar_rules[rule].name, cvarValue);

    lilac_save_player_details(client, sDetails);
    lilac_forward_client_cheat(client, CHEAT_CONVAR);

    char sExtra[64];
    FormatEx(sExtra, sizeof(sExtra), "Expected: %s", expected_text);
    lilac_discord_set_extra(client, CHEAT_CONVAR, sExtra);

    if (icvar[CVAR_LOG]) {
        lilac_log_setup_client(client);

        if (icvar[CVAR_CONVAR] == 1)
            Format(line_buffer, sizeof(line_buffer),
                "%s was detected and kicked for an invalid ConVar (%s).",
                line_buffer, sDetails);
        else if (icvar[CVAR_CONVAR] == 2)
            Format(line_buffer, sizeof(line_buffer),
                "%s %s for an invalid ConVar (%s).",
                line_buffer, LILAC_DETECTED_BANNED_TEXT(CHEAT_CONVAR), sDetails);

        lilac_log(true);

        if (icvar[CVAR_LOG_EXTRA])
            lilac_log_extra(client);
    }
    database_log(client, "cvar_invalid", icvar[CVAR_CONVAR] == 1 ? DATABASE_KICK : DATABASE_BAN);

    playerinfo_banned_flags[client][CHEAT_CONVAR] = true;

    if (icvar[CVAR_CONVAR] == 1) {
        lilac_discord_report(client, CHEAT_CONVAR, DISCORD_KICKED);
        KickClient(client, "[Lilac] %T", "ban_convar", client, sDetails);
    }
    else if (icvar[CVAR_CONVAR] == 2)
        lilac_ban_client(client, CHEAT_CONVAR);
}