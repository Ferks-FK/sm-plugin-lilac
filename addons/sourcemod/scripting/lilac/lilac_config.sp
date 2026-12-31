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

void lilac_config_setup()
{
    ConVar tcvar;

    hcvar[CVAR_ENABLE] = new Convar("lilac_enable", "1",
        "Enable Little Anti-Cheat.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_WELCOME] = new Convar("lilac_welcome", "0",
        "Welcome connecting players saying that the server is protected.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_AR] = new Convar("lilac_autorecorder", "0",
        "Enable AutoRecorder integration (Print the MatchID into logs via AutoRecorder, if it is installed).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_SB] = new Convar("lilac_sourcebans", "1",
        "Ban players via sourcebans++ (If it isn't installed, it will default to basebans).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_MA] = new Convar("lilac_materialadmin", "1",
        "Ban players via Material-Admin (Fork of Sourcebans++. If it isn't installed, will default to sourcebans++ or basebans).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_SOURCEIRC] = new Convar("lilac_sourceirc", "1",
        "Enable reflecting log messages to SourceIRC channels flagged with 'lilac', if SourceIRC is available.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_DISCORD] = new Convar("lilac_discord", "0",
        "Send reports to a Discord webhook (needs the REST in Pawn extension and lilac_discord_webhook).\n0 = Disabled.\n1 = Bans and kicks.\n2 = Bans, kicks and suspected detections.",
        FCVAR_PROTECTED, true, 0.0, true, 2.0);
    hcvar[CVAR_DISCORD_WEBHOOK] = new Convar("lilac_discord_webhook", "",
        "Discord webhook URL. Keep it private, anyone with it can post in your channel.",
        FCVAR_PROTECTED);
    hcvar[CVAR_DISCORD_ROLE] = new Convar("lilac_discord_role", "",
        "ID of a Discord role to mention when a player is banned (empty = no mention).",
        FCVAR_PROTECTED);
    hcvar[CVAR_DISCORD_ADDRESS] = new Convar("lilac_discord_address", "",
        "Server address (ip:port) shown in Discord reports (empty = detect it from hostip and hostport).",
        FCVAR_PROTECTED);
    hcvar[CVAR_DISCORD_LOGO] = new Convar("lilac_discord_logo", "",
        "Image URL used as icon and thumbnail in Discord reports (empty = none).",
        FCVAR_PROTECTED);
    hcvar[CVAR_LOG] = new Convar("lilac_log", "1",
        "Enable cheat logging.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_LOG_EXTRA] = new Convar("lilac_log_extra", "1",
        "0 = Disabled.\n1 = Log extra information on player banned.\n2 = Log extra information on everything.",
        FCVAR_PROTECTED, true, 0.0, true, 2.0);
    hcvar[CVAR_LOG_MISC] = new Convar("lilac_log_misc", "0",
        "Log when players are kicked for misc features, like interp exploits and on convar response failure.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_LOG_DATE] = new Convar("lilac_log_date", "{year}/{month}/{day} {hour}:{minute}:{second}",
        "Which date & time format to use when logging. Type: \"lilac_date_list\" for more info.",
        FCVAR_PROTECTED, false, 0.0, false, 0.0);
    hcvar[CVAR_BAN] = new Convar("lilac_ban", "1",
        "Enable banning of cheaters, set to 0 if you want to test Lilac before fully trusting it with bans.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_BAN_LENGTH] = new Convar("lilac_ban_length", "0",
        "How long bans should last in minutes (0 = forever).",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_BAN_LANGUAGE] = new Convar("lilac_ban_language", "1",
        "Ban reason language.\n0 = Use server's language.\n1 = Use the language of the cheater.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_CHEAT_WARN] = new Convar("lilac_cheat_warning", "1",
        "Alert admins in chat about potential cheaters.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_ANGLES] = new Convar("lilac_angles", "1",
        "Detect Angle-Cheats (Basic Anti-Aim, Legit Anti-Backstab and Duckspeed) (CS:S, DoD:S and HL2:DM only).\n-1 = Log only.\n0 = Disabled.\n1 = Enabled.",
        FCVAR_PROTECTED, true, -1.0, true, 1.0);
    hcvar[CVAR_PATCH_ANGLES] = new Convar("lilac_angles_patch", "1",
        "Patch Angle-Cheats (Basic Anti-Aim, Legit Anti-Backstab and Duckspeed).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_CHAT] = new Convar("lilac_chatclear", "1",
        "Detect Chat-Clear.\n-1 = Log only.\n0 = Disabled.\n1 = Enabled.",
        FCVAR_PROTECTED, true, -1.0, true, 1.0);
    hcvar[CVAR_CONVAR] = new Convar("lilac_convar", "1",
        "Detect basic invalid ConVars.\n-1 = Log only.\n0 = Disabled.\n1 = Kick.\n2 = Ban.",
        FCVAR_PROTECTED, true, -1.0, true, 2.0);
    hcvar[CVAR_NOLERP] = new Convar("lilac_nolerp", "1",
        "Detect NoLerp.\n-1 = Log only.\n0 = Disabled.\n1 = Enabled.",
        FCVAR_PROTECTED, true, -1.0, true, 1.0);
    hcvar[CVAR_BHOP] = new Convar("lilac_bhop", "5",
        "Bhop detection mode (Negative values = log-only).\n0 = Disabled.\n1&2 = Reserved (Invalid).\n3 = Custom (unlocks lilac_bhop_set command).\n4 = Low.\n5 = Medium.\n6 = High.",
        FCVAR_PROTECTED, true, -6.0, true, 6.0);
    hcvar[CVAR_AIMBOT] = new Convar("lilac_aimbot", "5",
        "Detect basic Aimbots.\n0 = Disabled.\n1 = Log only.\n5 or more = ban on n'th detection (Minimum possible is 5)",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_AIMBOT_AUTOSHOOT] = new Convar("lilac_aimbot_autoshoot", "1",
        "Detect Autoshoot.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_AIMLOCK] = new Convar("lilac_aimlock", "10",
        "Detect Aimlock.\n0 = Disabled.\n1 = Log only.\n5 or more = ban on n'th detection (Minimum possible is 5).",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_AIMLOCK_LIGHT] = new Convar("lilac_aimlock_light", "1",
        "Only process players who show suspicious aiming behavior for aimlock detection.\n0 = Off (all players checked).\n1 = On (only suspicious players checked, recommended).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_BACKTRACK_PATCH] = new Convar("lilac_backtrack_patch", "0",
        "Patch Backtrack.\n0 = Disabled (Recommended setting for SMAC compatibility).\n1 = Enabled.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_BACKTRACK_TOLERANCE] = new Convar("lilac_backtrack_tolerance", "0",
        "How tolerant the backtrack patch will be of tickcount changes.\n0 = No tolerance (recommended).\n1+ = n ticks tolerant.",
        FCVAR_PROTECTED, true, 0.0, true, 3.0);
    hcvar[CVAR_MAX_PING] = new Convar("lilac_max_ping", "0",
        "Ban players with too high of a ping for 3 minutes.\nThis is meant to deal with fakelatency, the ban length is just to prevent instant reconnects.\n0 = no ping limit, minimum possible is 100.",
        FCVAR_PROTECTED, true, 0.0, true, 1000.0);
    hcvar[CVAR_MAX_PING_SPEC] = new Convar("lilac_max_ping_spec", "0",
        "Move players with a high ping to spectator and warn them after this many seconds (Minimum possible is 30).",
        FCVAR_PROTECTED, true, 0.0, true, 90.0);
    hcvar[CVAR_MAX_LERP] = new Convar("lilac_max_lerp", "105",
        "Kicks players attempting to exploit interpolation, any interp higher than this value = kick.\nMinimum value possible = 105 (Default interp in games = 100).\n0 or less than 105 = Disabled.",
        FCVAR_PROTECTED, true, 0.0, true, 510.0); /* 500 is max possible. */
    hcvar[CVAR_MACRO] = new Convar("lilac_macro", "0",
        "Detect macros.\n-1 = Log only.\n0 = Disabled.\n1 = Enabled.\n2 = Enabled, but no logging.",
        FCVAR_PROTECTED, true, -1.0, true, 2.0);
    hcvar[CVAR_MACRO_WARNING] = new Convar("lilac_macro_warning", "1",
        "Warning mode for Macro detection:\n0 = No warning.\n1 = Warn player using macro.\n2 = Warn admins on server.\n3 = Warn everyone.",
        FCVAR_PROTECTED, true, 0.0, true, 3.0);
    hcvar[CVAR_MACRO_DEAL_METHOD] = new Convar("lilac_macro_method", "0",
        "What to do with players detected of using macros:\n0 = Kick.\n1 = Ban.",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_MACRO_MODE] = new Convar("lilac_macro_mode", "0",
        "What types of macros to detect:\n0 = All.\n1 = Auto-Jump.\n2 = Auto-Shoot.",
        FCVAR_PROTECTED, true, 0.0, true, 3.0);
    hcvar[CVAR_FILTER_NAME] = new Convar("lilac_filter_name", "2",
        "Filter invalid names (kicks players with invalid names).\n-1 = Log-Only.\n0 = Disabled.\n1 = Enabled, kick only.\n2 = Ban cheaters with newlines in names.",
        FCVAR_PROTECTED, true, -1.0, true, 2.0);
    hcvar[CVAR_FILTER_CHAT] = new Convar("lilac_filter_chat", "1",
        "Filter invalid characters in chat (block chat messages).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_LOSS_FIX] = new Convar("lilac_loss_fix", "1",
        "Ignore some cheat detections for players who have too much packet loss (bad connection to the server).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_NET_VETO] = new Convar("lilac_network_veto", "1",
        "Veto Aimbot & Aimlock detections when the player's connection makes timing-based analysis unreliable (ping, jitter, packet loss or choke).",
        FCVAR_PROTECTED, true, 0.0, true, 1.0);
    hcvar[CVAR_DATABASE] = new Convar("lilac_database", "",
        "Database to log detections to.\nempty = don't log to database\ndatabase name = log to this database (MySQL & SQLite supported)",
        FCVAR_PROTECTED);
    hcvar[CVAR_SPEEDHACK] = new Convar("lilac_speedhack", "3",
        "Detect Speedhack.\n0 = Disabled.\n1 = Log only.\n3 or more = ban on n'th detection (Minimum possible is 3).\nA fake choke bans by itself.",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_INFECTED_DMG] = new Convar("lilac_infected_damage", "3",
        "Detect infected damage exploit (L4D2 only).\n0 = Disabled.\n1 = Log only.\n3 or more = ban on n'th detection (Minimum possible is 3).\nIf a plugin changes the damage of an infected, set the limit of its class in addons/sourcemod/configs/lilac_infected_damage.cfg.",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_SURVIVOR_DMG] = new Convar("lilac_survivor_damage", "3",
        "Detect survivor burst-damage exploit against the Tank (L4D2 only).\n0 = Disabled.\n1 = Log only.\n3 or more = ban on n'th detection (Minimum possible is 3).\nIf your server changes weapon damage, set the limit of each weapon in addons/sourcemod/configs/lilac_survivor_damage.cfg.",
        FCVAR_PROTECTED, true, 0.0, false, 0.0);
    hcvar[CVAR_TELEMETRY] = new Convar("lilac_telemetry", "0",
        "Measurement and debug logs, they never change a decision.\n0 = Off.\n1 = Aimbot (smooth and shot files).\n2 = Speedhack (one line per player and map).\n4 = Network (command bursts).\n8 = Survivor damage clock file.\n16 = Bhop (perfect hops ratio in lilac.log).\nAdd the values to combine them (31 = all).",
        FCVAR_PROTECTED, true, 0.0, true, 31.0);

    for (int i = 0; i < CVAR_MAX; i++) {
        icvar[i] = clamp_cvar(i, hcvar[i].IntValue);
        hcvar[i].AddChangeHook(cvar_change);
    }

    /* After a plugin reload the ConVars already have their values and the
     * change hook doesn't run. */
    char date_format[512];
    hcvar[CVAR_LOG_DATE].GetString(date_format, sizeof(date_format));
    lilac_setup_date_format(date_format);
    lilac_bhop_set_preset();

    if ((tcvar = FindConVar("sv_maxupdaterate")) != null) {
        tcvar.AddChangeHook(cvar_change);
        lilac_lerp_maxupdaterate_changed(tcvar.IntValue);
    }
    else {
        /* Assume the value is 0 if we can't fetch it. */
        lilac_lerp_maxupdaterate_changed(0);
    }

    /* If the server allows clients to set the interp ratio to
    *     whatever they want, then false positives become possible.
    * Thanks RoseTheFox / Bud for reporting this :) */
    if ((tcvar = FindConVar("sv_client_min_interp_ratio")) != null) {
        tcvar.AddChangeHook(cvar_change);
        lilac_lerp_ratio_changed(tcvar.IntValue);

        if ((tcvar = FindConVar("sv_client_max_interp_ratio")) != null) {
            tcvar.AddChangeHook(cvar_change);
            lilac_lerp_ratio_changed(tcvar.IntValue);
        }
        else {
            lilac_lerp_ratio_changed(0);
        }
    }
    else {
        lilac_lerp_ratio_changed(0);
    }

    if ((tcvar = FindConVar("sv_cheats")) != null) {
        tcvar.AddChangeHook(cvar_change);
        sv_cheats = tcvar.IntValue;
    }
    else {
        sv_cheats = 1;
    }

    RegServerCmd("lilac_date_list", lilac_date_list, "Lists date formatting options", 0);
    RegServerCmd("lilac_set_ban_length", lilac_set_ban_length, "Sets custom ban lengths for specific cheats.", 0);
    RegServerCmd("lilac_get_bans_length", lilac_get_bans_length, "Shows current ban lengths for all cheat types.", 0);
    RegServerCmd("lilac_ban_status", lilac_ban_status, "Prints banning status to server console.", 0);
    RegServerCmd("lilac_survivor_damage_reload", lilac_survivor_damage_reload, "Reads the survivor damage limits file again.", 0);
    RegServerCmd("lilac_infected_damage_reload", lilac_infected_damage_reload, "Reads the infected damage limits file again.", 0);
    RegServerCmd("lilac_bhop_set", lilac_bhop_set, "Sets Custom Bhop settings", 0);
    RegServerCmd("lilac_discord_test", lilac_discord_test, "Sends a test report to the Discord webhook. Usage: lilac_discord_test [ban|kick|suspect]", 0);

    /* Legacy check, execute old config location.
    * Uses github.com/kidfearless/Auto-Exec-Config-Class */
    if (FileExists("cfg/lilac_config.cfg", false, NULL_STRING))
        Convar.CreateConfig("lilac_config", "");
    else
        Convar.CreateConfig("lilac_config", "sourcemod");
}

public void OnConfigsExecuted()
{
	static bool run_status_ban = true;

	if (run_status_ban)
		lilac_ban_status(0);

	lilac_bhop_refresh();

	run_status_ban = false;

	Database_OnConfigExecuted();
}

/* What lilac_bhop_set was given. Kept as typed, the usable value depends on
 * the tickrate, which is only right after the first frame. */
static float bhop_custom[BHOP_MAX];
static bool bhop_custom_set[BHOP_MAX];

static int bhop_custom_value(int index)
{
	float fl = bhop_custom[index];
	int value = RoundToNearest(fl);

	if (index == BHOP_INDEX_AIR)
		value = RoundToCeil(tick_rate * ((fl > 1.0) ? 1.0 : fl));

	/* Total can't be lower than the min, the others can be 0 (off). */
	if (value < bhop_settings_min[index] && (value != 0 || index == BHOP_INDEX_TOTAL))
		value = bhop_settings_min[index];

	return value;
}

public Action lilac_bhop_set(int args)
{
	char buffer[16];
	float fl = 0.0;
	int value = 0;
	int index = 0;

	if (intabs(icvar[CVAR_BHOP]) != BHOP_MODE_CUSTOM) {
		PrintToServer("Error: Must be in custom mode, set 'lilac_bhop' to %d.",
			BHOP_MODE_CUSTOM);
		return Plugin_Handled;
	}
	else if (args < 2) {
		PrintToServer("Error: too few arguments.\nUsage: lilac_bhop_set <type> <value>");
		PrintToServer("Examples:");
		PrintToServer("\tlilac_bhop_set min 7");
		PrintToServer("\tlilac_bhop_set ticks -1");
		PrintToServer("\tlilac_bhop_set max 15");
		PrintToServer("\tlilac_bhop_set air 0.3");
		PrintToServer("\tlilac_bhop_set total 4");
		PrintToServer("\nType list:");
		PrintToServer("\tmin   - Minimum consecutive perfect bhops to trigger a detection.");
		PrintToServer("\tticks - Jump tick buffer before min is ignored.");
		PrintToServer("\tmax   - Maximum consecutive perfect bhops to trigger an instant ban.");
		PrintToServer("\tair   - Minimum air-time between bhops in seconds.");
		PrintToServer("\ttotal - How many detections before banning.");
		PrintToServer("\n");
		print_current_bhop_settings();

		return Plugin_Handled;
	}

	GetCmdArg(2, buffer, sizeof(buffer));
	fl = StringToFloat(buffer);
	GetCmdArg(1, buffer, sizeof(buffer));

	/* Working with strings is always the least fun part ): */
	if (StrEqual(buffer, "min", false)
		|| StrEqual(buffer, "minimal", false)
		|| StrEqual(buffer, "minimum", false)) {
		index = BHOP_INDEX_MIN;
	}
	else if (StrEqual(buffer, "jump", false)
		|| StrEqual(buffer, "jumps", false)
		|| StrEqual(buffer, "tick", false)
		|| StrEqual(buffer, "ticks", false)
		|| StrEqual(buffer, "buf", false)
		|| StrEqual(buffer, "buff", false)
		|| StrEqual(buffer, "buffer", false)
		|| StrEqual(buffer, "jump_tick", false)
		|| StrEqual(buffer, "jump_ticks", false)
		|| StrEqual(buffer, "jumptick", false)
		|| StrEqual(buffer, "jumpticks", false)) {
		index = BHOP_INDEX_JUMP;
	}
	else if (StrEqual(buffer, "max", false)
		|| StrEqual(buffer, "maximal", false)
		|| StrEqual(buffer, "maximum", false)) {
		index = BHOP_INDEX_MAX;
	}
	else if (StrEqual(buffer, "air", false)
		|| StrEqual(buffer, "air-time", false)
		|| StrEqual(buffer, "airtime", false)) {
		index = BHOP_INDEX_AIR;
	}
	else if (StrEqual(buffer, "tot", false)
		|| StrEqual(buffer, "total", false)
		|| StrEqual(buffer, "all", false)
		|| StrEqual(buffer, "detection", false)
		|| StrEqual(buffer, "detections", false)) {
		index = BHOP_INDEX_TOTAL;
	}
	else {
		PrintToServer("Error: Unknown type \"%s\"", buffer);
		return Plugin_Handled;
	}

	bhop_custom[index] = fl;
	bhop_custom_set[index] = true;
	value = bhop_custom_value(index);

	if (index != BHOP_INDEX_TOTAL && index != BHOP_INDEX_AIR && value > RoundToNearest(fl))
		PrintToServer("Warning: Minimum value is %d, use '0' to disable feature.",
			bhop_settings_min[index]);

	if (index == BHOP_INDEX_AIR)
		PrintToServer("[Lilac] Changed Bhop setting \"%s\" to %d ticks.",
			buffer, value);
	else
		PrintToServer("[Lilac] Changed Bhop setting \"%s\" to %d.",
			buffer, value);

	bhop_settings[index] = value;
	print_current_bhop_settings();

	/* Both being 0 means we won't detect anything, lol.
	 * So let's warn the admin :) */
	if (!bhop_settings[BHOP_INDEX_MIN] && !bhop_settings[BHOP_INDEX_MAX])
		PrintToServer("Warning: Min and Max are set to 0, bhop detection is now disabled!");

	return Plugin_Handled;
}

static void print_current_bhop_settings()
{
	/* Yeah, a little messy... */
	PrintToServer("Current Bhop values:");
	PrintToServer("    Type  : Min possible : Current");
	PrintToServer("    Min   : %2d           : %d", bhop_settings_min[BHOP_INDEX_MIN], bhop_settings[BHOP_INDEX_MIN]);
	if (bhop_settings[BHOP_INDEX_JUMP] == -1)
		PrintToServer("    Ticks : %2d           : %d", bhop_settings_min[BHOP_INDEX_JUMP], bhop_settings[BHOP_INDEX_JUMP]);
	else
		PrintToServer("    Ticks : %2d           : %d (+%d = %d total)", bhop_settings_min[BHOP_INDEX_JUMP], bhop_settings[BHOP_INDEX_JUMP], bhop_settings[BHOP_INDEX_MIN], bhop_settings[BHOP_INDEX_JUMP] + bhop_settings[BHOP_INDEX_MIN]);
	PrintToServer("    Max   : %2d           : %d", bhop_settings_min[BHOP_INDEX_MAX], bhop_settings[BHOP_INDEX_MAX]);
	PrintToServer("    Air   : %2d           : %d", bhop_settings_min[BHOP_INDEX_AIR], bhop_settings[BHOP_INDEX_AIR]);
	PrintToServer("    Total : %2d           : %d", bhop_settings_min[BHOP_INDEX_TOTAL], bhop_settings[BHOP_INDEX_TOTAL]);
}

public Action lilac_ban_status(int args)
{
    char tmp[24];

    PrintToServer("====[Little Anti-Cheat %s - Ban Status]====", PLUGIN_VERSION);
    PrintToServer("Checking ban plugins and third party plugins:");

    PrintToServer("AutoRecorder:");
    PrintToServer("\tLoaded: %s", ((LibraryExists("autorecorder")) ? "Yes" : "No"));
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("AR_GetMatchID")) ? "Yes" : "No"));
    PrintToServer("\tConVar: lilac_autorecorder = %d", icvar[CVAR_AR]);

    PrintToServer("SourceTV Manager (demo tick in logs):");
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("SourceTV_GetRecordingTick")) ? "Yes" : "No"));

    if (g_bGame == Engine_Left4Dead2) {
        lilac_infected_damage_print_limits();
        lilac_survivor_damage_print_limits();
    }

    PrintToServer("Material-Admin:");
    PrintToServer("\tLoaded: %s", ((LibraryExists("materialadmin")) ? "Yes" : "No"));
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("MABanPlayer")) ? "Yes" : "No"));
    PrintToServer("\tConVar: lilac_materialadmin = %d", icvar[CVAR_MA]);

    PrintToServer("Sourcebans++:");
    PrintToServer("\tLoaded: %s", ((LibraryExists("sourcebans++")) ? "Yes" : "No"));
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("SBPP_BanPlayer")) ? "Yes" : "No"));
    PrintToServer("\tConVar: lilac_sourcebans = %d", icvar[CVAR_SB]);

    PrintToServer("Sourcebans (Old):");
    PrintToServer("\tLoaded: %s", ((LibraryExists("sourcebans")) ? "Yes" : "No"));
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("SBBanPlayer")) ? "Yes" : "No"));
    PrintToServer("\tConVar: lilac_sourcebans = %d", icvar[CVAR_SB]);

    PrintToServer("SourceIRC:");
    PrintToServer("\tNative Exists: %s", ((NATIVE_EXISTS("IRC_MsgFlaggedChannels")) ? "Yes" : "No"));
    PrintToServer("\tConVar: lilac_sourceirc = %d", icvar[CVAR_SOURCEIRC]);
    if (icvar[CVAR_SOURCEIRC] && NATIVE_EXISTS("IRC_MsgFlaggedChannels"))
        IRC_MsgFlaggedChannels("lilac", "[LILAC] is active and logging to SourceIRC!");

    switch (lilac_get_ban_backend()) {
    case BAN_BACKEND_BASEBANS: { strcopy(tmp, sizeof(tmp), "BaseBans"); }
    case BAN_BACKEND_SOURCEBANS: { strcopy(tmp, sizeof(tmp), "SourceBans (Old)"); }
    case BAN_BACKEND_SOURCEBANSPP: { strcopy(tmp, sizeof(tmp), "SourceBans++"); }
    case BAN_BACKEND_MATERIALADMIN: { strcopy(tmp, sizeof(tmp), "Material-Admin"); }
    default: return Plugin_Handled;
    }

    PrintToServer("\nBanning will go though %s.\n", tmp);

    return Plugin_Handled;
}

public Action lilac_set_ban_length(int args)
{
	char feature[32], length[32];
	int index = -1;
	int time;

	if (args < 2) {
		PrintToServer("Error: Too few arguments.\nUsage: lilac_set_ban_length <cheat> <minutes>");
		PrintToServer("Example:\n\tlilac_set_ban_length bhop 15\n\t(Sets bhop ban to 15 minutes)");
		PrintToServer("\nIf ban length is -1, then the ban length will be the ConVar lilac_ban_length's value.");
		PrintToServer("\nPossible cheat arguments:");

		for (int i = 0; i < CHEAT_MAX; i++) {
			if (cheat_info[i].command[0])
				PrintToServer("\tlilac_set_ban_length %s <minutes>", cheat_info[i].command);
		}

		PrintToServer("");

		return Plugin_Handled;
	}

	GetCmdArg(1, feature, sizeof(feature));

	for (int i = 0; i < CHEAT_MAX; i++) {
		if (!cheat_info[i].command[0])
			continue;

		if (StrEqual(feature, cheat_info[i].command, false)
			|| (cheat_info[i].alias[0] && StrEqual(feature, cheat_info[i].alias, false)))
			index = i;
	}

	if (index == -1) {
		PrintToServer("Error: Unknown cheat feature \"%s\"", feature);
		return Plugin_Handled;
	}

	GetCmdArg(2, length, sizeof(length));
	time = StringToInt(length, 10);

	/* Macro exception. */
	if (index == CHEAT_MACRO) {
		if (time > 60)
			time = 60;
		else if (time < 15)
			time = 15;
	}
	else if (time < -1)
		time = -1;

	ban_length_overwrite[index] = time;

	/* Show confirmation message with new ban length */
	char cheat_name[32];
	GetCheatName(index, cheat_name, sizeof(cheat_name));

	if (time == -1) {
		PrintToServer("[Lilac] Changed %s ban length to use global ConVar 'lilac_ban_length' (%d minutes).", 
			cheat_name, icvar[CVAR_BAN_LENGTH]);
	} else if (time == 0) {
		PrintToServer("[Lilac] Changed %s ban length to permanent ban.", cheat_name);
	} else {
		PrintToServer("[Lilac] Changed %s ban length to %d minutes.", cheat_name, time);
	}

	return Plugin_Handled;
}

public Action lilac_get_bans_length(int args)
{
	PrintToServer("====[Little Anti-Cheat %s - Ban Length Status]====", PLUGIN_VERSION);
	PrintToServer("Current ban lengths for each cheat type:");
	PrintToServer("(Values in minutes, -1 = Use global ConVar 'lilac_ban_length')");
	PrintToServer("");

	PrintToServer("Cheat Type              : Custom Length : Effective Length");
	PrintToServer("----------------------------------------------------");

	for (int i = 0; i < CHEAT_MAX; i++) {
		char cheat_name[32];

		if (!cheat_info[i].command[0])
			continue;

		GetCheatName(i, cheat_name, sizeof(cheat_name));
		PrintToServer("%-24s: %-13d : %d", cheat_name, ban_length_overwrite[i], get_ban_length(i));
	}

	PrintToServer("");
	PrintToServer("Global ConVar 'lilac_ban_length' = %d minutes", icvar[CVAR_BAN_LENGTH]);
	PrintToServer("(0 = permanent ban)");

	return Plugin_Handled;
}

public Action lilac_date_list(int args)
{
	PrintToServer("=======[Lilac Date Formatting]=======");
	PrintToServer("Manual formatting:");
	PrintToServer("\t{raw} = Skips the special formatting listed here");
	PrintToServer("\t        and lets you insert your own formatting");
	PrintToServer("\t        (see: http://www.cplusplus.com/reference/ctime/strftime/).");
	PrintToServer("Example:\n\t{raw}%%Y/%%m/%%d %%H:%%M:%%S");
	PrintToServer("Dates:");
	PrintToServer("\t{year}    = Numerical year  (2020).");
	PrintToServer("\t{month}   = Numerical month   (12).");
	PrintToServer("\t{day}     = Numerical day     (28).");
	PrintToServer("Time:");
	PrintToServer("\t{hour}    = 24 hour format.");
	PrintToServer("\t{hours}   = 24 hour format.");
	PrintToServer("\t{24hour}  = 24 hour format.");
	PrintToServer("\t{24hours} = 24 hour format.");
	PrintToServer("\t{12hour}  = 12 hour format.");
	PrintToServer("\t{12hours} = 12 hour format.");
	PrintToServer("\t{pm}      = Insert AM/PM.");
	PrintToServer("\t{am}      = Insert AM/PM.");
	PrintToServer("\t{minute}  = Minute.");
	PrintToServer("\t{minutes} = Minute.");
	PrintToServer("\t{second}  = Second.");
	PrintToServer("\t{seconds} = Second.");
	PrintToServer("Using flags example: {year}/{month}/{day} {hour}:{minute}:{second}");

	return Plugin_Continue;
}

public void cvar_change(ConVar convar, const char[] oldValue, const char[] newValue)
{
	for (int i = 0; i < CVAR_MAX; i++) {
		/* Thanks to MAGNAT2645 for informing me I could do this! */
		if (convar == hcvar[i]) {
			lilac_cvar_changed(i, newValue);
			return;
		}
	}

	char cvarname[64];
	convar.GetName(cvarname, sizeof(cvarname));

	if (StrEqual(cvarname, "sv_maxupdaterate", false)) {
		/* NoLerp checks need to know this value. */
		lilac_lerp_maxupdaterate_changed(StringToInt(newValue));

		/* Changing this convar mid-game can cause false positives.
		 * Ignore players already in-game. */
		for (int i = 1; i <= MaxClients; i++)
			lilac_lerp_ignore_nolerp_client(i);
	}
	else if (StrEqual(cvarname, "sv_client_min_interp_ratio", false)
		|| StrEqual(cvarname, "sv_client_max_interp_ratio", false)) {
		lilac_lerp_ratio_changed(StringToInt(newValue));
	}
	else if (StrEqual(cvarname, "sv_cheats", false)) {
		sv_cheats = StringToInt(newValue);

		/* Delay convar checks for 30 seconds. */
		time_sv_cheats = GetTime() + QUERY_TIMEOUT;
	}
}

/* A Lilac ConVar changed. Most of them only need the new number. */
static void lilac_cvar_changed(int cvar, const char[] value)
{
	int old = icvar[cvar];

	icvar[cvar] = clamp_cvar(cvar, StringToInt(value));

	switch (cvar) {
	case CVAR_LOG_DATE: {
		char testdate[512];

		lilac_setup_date_format(value);
		FormatTime(testdate, sizeof(testdate), dateformat, GetTime());
		PrintToServer("Date Format Preview: %s", testdate);
	}
	case CVAR_BAN: {
		if (!icvar[cvar])
			PrintToServer("[Little Anti-Cheat %s] WARNING: 'lilac_ban' has been set to 0, banning of cheaters has been disabled.", PLUGIN_VERSION);
	}
	case CVAR_BHOP: {
		for (int i = 0; i < BHOP_MAX; i++)
			bhop_custom_set[i] = false;

		lilac_bhop_set_preset();
	}
	case CVAR_BACKTRACK_TOLERANCE: {
		if (icvar[cvar] > 2)
			PrintToServer("[Little Anti-Cheat %s] WARNING: It is not recommeded to set backtrack tolerance above 2, only do this if you understand what this means.", PLUGIN_VERSION);
	}
	case CVAR_MACRO: {
		if (icvar[cvar] > 0)
			PrintToServer("[Little Anti-Cheat %s] WARNING: It's recommended to use log-only method for now.", PLUGIN_VERSION);

		/* Settings changed, reset counters. */
		for (int i = 1; i <= MaxClients; i++)
			lilac_macro_reset_client(i);
	}
	case CVAR_TELEMETRY: {
		if (!(old & TELEMETRY_NETWORK) && (icvar[cvar] & TELEMETRY_NETWORK))
			lilac_network_burst_reset_all();

		lilac_log_telemetry_setup();
	}
	case CVAR_DISCORD_WEBHOOK: {
		/* A new URL may fix whatever made the last one fail. */
		lilac_discord_reset();
	}
	}
}

/* The value a module really uses, on load and on change. */
static int clamp_cvar(int cvar, int value)
{
	switch (cvar) {
	case CVAR_CONVAR: { return (value > 2) ? 2 : value; }
	case CVAR_AIMBOT: { return (value > 2 && value < AIMBOT_BAN_MIN) ? AIMBOT_BAN_MIN : value; }
	case CVAR_AIMLOCK: { return (value > 2 && value < AIMLOCK_BAN_MIN) ? AIMLOCK_BAN_MIN : value; }
	case CVAR_MAX_PING_SPEC: { return (value < 30) ? 0 : value; }
	}

	return value;
}

static int bclamp(int n, int idx)
{
	return ((n < bhop_settings_min[idx]) ? bhop_settings_min[idx] : n);
}

void lilac_bhop_set_preset()
{
	int mode = intabs(icvar[CVAR_BHOP]);

	switch (mode) {
	/* Backwards compatibility, mode 1 & 2 don't exist anymore.
	 * If a config is already set to use these, change mode to medium. */
	case BHOP_MODE_RESERVED_1, BHOP_MODE_RESERVED_2: {
		PrintToServer("[Lilac] Warning: Bhop mode 1 & 2 has been disabled, setting Bhop mode to %d (Medium).",
			BHOP_MODE_MEDIUM);
		hcvar[CVAR_BHOP].SetInt(BHOP_MODE_MEDIUM, false, false);
	}
	case BHOP_MODE_LOW, BHOP_MODE_CUSTOM: {
		/* Can't do switch fall-through in SourcePawn.
		 * Makes me miss C :( */
		if (mode == BHOP_MODE_CUSTOM) {
			PrintToServer("[Lilac] WARNING: DO NOT USE CUSTOM BHOP MODE UNLESS YOU KNOW WHAT YOU ARE DOING!");
		}

		/* Most of these clamps aren't necessary,
		 * but in-case I change the presets in the future,
		 * these are nice :) */
		bhop_settings[BHOP_INDEX_MIN] = bclamp(10, BHOP_INDEX_MIN);
		bhop_settings[BHOP_INDEX_JUMP] = 5;
		bhop_settings[BHOP_INDEX_MAX] = bclamp(25, BHOP_INDEX_MAX);
		bhop_settings[BHOP_INDEX_AIR] = RoundToCeil(tick_rate * 0.3);
		bhop_settings[BHOP_INDEX_TOTAL] = bclamp(5, BHOP_INDEX_TOTAL);
	}
	case BHOP_MODE_MEDIUM: {
		bhop_settings[BHOP_INDEX_MIN] = bclamp(7, BHOP_INDEX_MIN);
		bhop_settings[BHOP_INDEX_JUMP] = -1;
		bhop_settings[BHOP_INDEX_MAX] = bclamp(20, BHOP_INDEX_MAX);
		bhop_settings[BHOP_INDEX_AIR] = RoundToCeil(tick_rate * 0.3);
		bhop_settings[BHOP_INDEX_TOTAL] = bclamp(3, BHOP_INDEX_TOTAL);
	}
	case BHOP_MODE_HIGH: {
		bhop_settings[BHOP_INDEX_MIN] = bclamp(5, BHOP_INDEX_MIN);
		bhop_settings[BHOP_INDEX_JUMP] = 8; /* 5 for SMAC bypass, and 3 as buffer. */
		bhop_settings[BHOP_INDEX_MAX] = bclamp(20, BHOP_INDEX_MAX);
		bhop_settings[BHOP_INDEX_AIR] = RoundToCeil(tick_rate * 0.3);
		bhop_settings[BHOP_INDEX_TOTAL] = bclamp(1, BHOP_INDEX_TOTAL);
	}
	}

	print_current_bhop_settings();
}

/* Applies the preset again and, in custom mode, what lilac_bhop_set changed. */
void lilac_bhop_refresh()
{
	lilac_bhop_set_preset();

	if (intabs(icvar[CVAR_BHOP]) != BHOP_MODE_CUSTOM)
		return;

	for (int i = 0; i < BHOP_MAX; i++) {
		if (bhop_custom_set[i])
			bhop_settings[i] = bhop_custom_value(i);
	}

	print_current_bhop_settings();
}

static void lilac_setup_date_format(const char []format)
{
	strcopy(dateformat, sizeof(dateformat), format);

	if (ReplaceString(dateformat, sizeof(dateformat), "{raw}", "", false))
		return;

	ReplaceString(dateformat, sizeof(dateformat), "%%", "%%%%", false);

	ReplaceString(dateformat, sizeof(dateformat), "{year}", "%Y", false);
	ReplaceString(dateformat, sizeof(dateformat), "{month}", "%m", false);
	ReplaceString(dateformat, sizeof(dateformat), "{day}", "%d", false);

	ReplaceString(dateformat, sizeof(dateformat), "{hour}", "%H", false);
	ReplaceString(dateformat, sizeof(dateformat), "{hours}", "%H", false);
	ReplaceString(dateformat, sizeof(dateformat), "{24hour}", "%H", false);
	ReplaceString(dateformat, sizeof(dateformat), "{24hours}", "%H", false);
	ReplaceString(dateformat, sizeof(dateformat), "{12hour}", "%I", false);
	ReplaceString(dateformat, sizeof(dateformat), "{12hours}", "%I", false);
	ReplaceString(dateformat, sizeof(dateformat), "{pm}", "%p", false);
	ReplaceString(dateformat, sizeof(dateformat), "{am}", "%p", false);

	ReplaceString(dateformat, sizeof(dateformat), "{minute}", "%M", false);
	ReplaceString(dateformat, sizeof(dateformat), "{minutes}", "%M", false);
	ReplaceString(dateformat, sizeof(dateformat), "{second}", "%S", false);
	ReplaceString(dateformat, sizeof(dateformat), "{seconds}", "%S", false);
}
