#include <amxmodx>
#include <fakemeta>

#include "vote"

new g_games[][] = {"Half-Life", "Opposing Force", "Blue Shift", "Uplink"};

// Chapter starts: the maps with a worldspawn "chaptertitle", names from each game's titles.txt.
new g_chapterGames[] = {
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    2, 2, 2, 2, 2, 2, 2, 2,
    3
};
new g_chapterNames[][] = {
    "Hazard Course", "Black Mesa Inbound", "Anomalous Materials", "Unforeseen Consequences", "Office Complex",
    "^"We've Got Hostiles^"", "Blast Pit", "Power Up", "On A Rail", "Apprehension", "Residue Processing",
    "Questionable Ethics", "Surface Tension", "^"Forget About Freeman!^"", "Lambda Core", "Xen", "Gonarch's Lair",
    "Interloper", "Nihilanth",

    "Boot Camp", "Incoming", "Welcome to Black Mesa", "^"We Are Pulling Out^"", "Missing in Action", "Friendly Fire",
    "We Are Not Alone", "Crush Depth", "Vicarious Reality", "Pit Worm's Nest", "Foxtrot Uniform", "^"The Package^"",
    "Worlds Collide", "Conclusion",

    "Hazard Course", "Living Quarters Outbound", "Insecurity", "Duty Calls", "Captive Freight", "Focal Point",
    "Power Struggle", "A Leap of Faith",

    "Uplink"
};
new g_chapterMaps[][] = {
    "t0a0", "c0a0", "c1a0", "c1a0c", "c1a2", "c1a3", "c1a4", "c2a1", "c2a2", "c2a3", "c2a4", "c2a4d", "c2a5", "c3a1",
    "c3a2e", "c4a1", "c4a2", "c4a1a", "c4a3",

    "ofboot0", "of0a0", "of1a1", "of1a5", "of2a1", "of2a4", "of3a1", "of3a4", "of4a1", "of4a4", "of5a1", "of6a1",
    "of6a4b", "of7a0",

    "ba_hazard1", "ba_tram1", "ba_security1", "ba_canal1", "ba_yard1", "ba_xen1", "ba_power1", "ba_teleport1",

    "hldemo1"
};

new g_skills[][] = {"Easy", "Medium", "Hard"};

get_skill() {
    return clamp(get_cvar_num("skill"), 1, 3);
}

public plugin_init() {
    register_plugin("Coop Menu", __DATE__, "GoldSrc.one");

    register_clcmd("say coop", "coop_menu");
    register_clcmd("say /coop", "coop_menu");
    register_clcmd("say !coop", "coop_menu");
}

bool:is_admin(player_id) {
    return (get_user_flags(player_id) & ADMIN_CVAR) != 0;
}

public coop_menu(player_id) {
    new menu = menu_create("Coop menu", "coop_menu_handler");
    menu_additem(menu, "Teleport to player");
    menu_additem(menu, "Change level");
    new skill[32];
    format(skill, 31, "Change skill (now: %s)", g_skills[get_skill() - 1]);
    menu_additem(menu, skill);
    if(is_admin(player_id))
        menu_additem(menu, get_cvar_num("sv_cheats") ? "Cheats: on" : "Cheats: off");
    menu_display(player_id, menu);
    return PLUGIN_HANDLED;
}

public coop_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    if(item == 0)
        teleport_menu(player_id);
    if(item == 1)
        games_menu(player_id);
    if(item == 2)
        skill_menu(player_id);
    if(item == 3 && is_admin(player_id)) {
        new cheats = !get_cvar_num("sv_cheats");
        set_cvar_num("sv_cheats", cheats);
        ANNOUNCE(player_id, "%s has %s cheats", cheats ? "enabled" : "disabled");
    }
    return PLUGIN_HANDLED;
}

// Exit in a submenu goes one level up.
submenu_display(player_id, menu) {
    menu_setprop(menu, MPROP_EXITNAME, "Back");
    menu_display(player_id, menu);
}

teleport_menu(player_id) {
    new menu = menu_create("Teleport to player", "teleport_menu_handler");
    for(new i = 1; i <= get_maxplayers(); i++) {
        if(i == player_id || !is_user_connected(i) || !is_user_alive(i))
            continue;

        new name[64], userid[8];
        get_user_name(i, name, 63);
        num_to_str(get_user_userid(i), userid, 7);
        menu_additem(menu, name, userid);
    }
    if(!menu_items(menu)) {
        menu_destroy(menu);
        client_print(player_id, print_chat, "There is nobody to teleport to.");
        return;
    }
    submenu_display(player_id, menu);
}

public teleport_menu_handler(player_id, menu, item) {
    if(item < 0) {
        menu_destroy(menu);
        if(item == MENU_EXIT)
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new info[8], access, callback;
    menu_item_getinfo(menu, item, access, info, 7, _, _, callback);
    menu_destroy(menu);

    new target = find_player("k", str_to_num(info));
    if(!target || !is_user_alive(target) || !is_user_alive(player_id)) {
        client_print(player_id, print_chat, "Cannot teleport right now.");
        return PLUGIN_HANDLED;
    }

    new Float:vec[3];
    pev(target, pev_origin, vec);
    engfunc(EngFunc_SetOrigin, player_id, vec);
    pev(target, pev_velocity, vec);
    set_pev(player_id, pev_velocity, vec);
    pev(target, pev_angles, vec);
    set_pev(player_id, pev_angles, vec);
    pev(target, pev_v_angle, vec);
    set_pev(player_id, pev_v_angle, vec);
    set_pev(player_id, pev_fixangle, 1);
    // a crouched target can sit where standing doesn't fit
    set_pev(player_id, pev_flags, (pev(player_id, pev_flags) & ~FL_DUCKING) | (pev(target, pev_flags) & FL_DUCKING));
    return PLUGIN_HANDLED;
}

bool:has_chapters(iGame) {
    for(new i = 0; i < sizeof(g_chapterMaps); i++)
        if(g_chapterGames[i] == iGame && is_map_valid(g_chapterMaps[i]))
            return true;
    return false;
}

games_menu(player_id) {
    new menu = menu_create("Change level", "games_menu_handler");
    for(new iGame = 0; iGame < sizeof(g_games); iGame++) {
        if(!has_chapters(iGame))
            continue;

        new info[4];
        num_to_str(iGame, info, 3);
        menu_additem(menu, g_games[iGame], info);
    }
    submenu_display(player_id, menu);
}

public games_menu_handler(player_id, menu, item) {
    if(item < 0) {
        menu_destroy(menu);
        if(item == MENU_EXIT)
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new info[4], access, callback;
    menu_item_getinfo(menu, item, access, info, 3, _, _, callback);
    menu_destroy(menu);

    chapters_menu(player_id, str_to_num(info));
    return PLUGIN_HANDLED;
}

chapters_menu(player_id, iGame) {
    new menu = menu_create(g_games[iGame], "chapters_menu_handler");
    for(new i = 0; i < sizeof(g_chapterMaps); i++) {
        if(g_chapterGames[i] != iGame || !is_map_valid(g_chapterMaps[i]))
            continue;

        new info[4];
        num_to_str(i, info, 3);
        menu_additem(menu, g_chapterNames[i], info);
    }
    submenu_display(player_id, menu);
}

public chapters_menu_handler(player_id, menu, item) {
    if(item < 0) {
        menu_destroy(menu);
        if(item == MENU_EXIT)
            games_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new info[4], access, callback;
    menu_item_getinfo(menu, item, access, info, 3, _, _, callback);
    menu_destroy(menu);

    change_level_vote(player_id, str_to_num(info));
    return PLUGIN_HANDLED;
}

change_level_vote(player_id, chapter) {
    new playerName[64];
    get_user_name(player_id, playerName, 64);
    new menuTitle[256];
    format(menuTitle, 256, "Change level to %s: %s (%s)? %s has started the vote.",
        g_games[g_chapterGames[chapter]], g_chapterNames[chapter], g_chapterMaps[chapter], playerName);
    g_voteValue = chapter;
    vote_menu(player_id, menuTitle, "change_level");
}

public change_level() {
    ANNOUNCE(g_votePlayerId, "%s has changed the level to %s", g_chapterNames[g_voteValue]);
    server_cmd("changelevel %s", g_chapterMaps[g_voteValue]);
}

skill_menu(player_id) {
    new menu = menu_create("Change skill", "skill_menu_handler");
    for(new i = 0; i < sizeof(g_skills); i++)
        menu_additem(menu, g_skills[i]);
    submenu_display(player_id, menu);
}

public skill_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    if(item < 0) {
        if(item == MENU_EXIT)
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new playerName[64];
    get_user_name(player_id, playerName, 64);
    new menuTitle[256];
    format(menuTitle, 256, "Change skill to %s (now %s)? %s has started the vote.", g_skills[item], g_skills[get_skill() - 1], playerName);
    g_voteValue = item + 1;
    vote_menu(player_id, menuTitle, "change_skill");
    return PLUGIN_HANDLED;
}

public change_skill() {
    ANNOUNCE(g_votePlayerId, "%s has changed the skill to %s, it will take effect after a level change", g_skills[g_voteValue - 1]);
    set_cvar_num("skill", g_voteValue);
}
