#include <amxmodx>
#include <fakemeta>

#include "crossplay"
#include "vote"
#include "coop_checkpoints"
#include "coop_equip"

new g_games[][] = {"Half-Life", "Opposing Force", "Blue Shift", "Uplink", "Decay"};

new g_chapterGames[] = {
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    2, 2, 2, 2, 2, 2, 2, 2,
    3,
    4, 4, 4, 4, 4, 4, 4, 4, 4, 4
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

    "Uplink",

    "Dual Access", "Hazardous Course", "Surface Call", "Resonance", "Domestic Violence", "Code Green", "Crossfire",
    "Intensity", "Rift", "Xen Attacks"
};
new g_chapterMaps[][] = {
    "t0a0", "c0a0", "c1a0", "c1a0c", "c1a2", "c1a3", "c1a4", "c2a1", "c2a2", "c2a3", "c2a4", "c2a4d", "c2a5", "c3a1",
    "c3a2e", "c4a1", "c4a2", "c4a1a", "c4a3",

    "ofboot0", "of0a0", "of1a1", "of1a5", "of2a1", "of2a4", "of3a1", "of3a4", "of4a1", "of4a4", "of5a1", "of6a1",
    "of6a4b", "of7a0",

    "ba_hazard1", "ba_tram1", "ba_security1", "ba_canal1", "ba_yard1", "ba_xen1", "ba_power1", "ba_teleport1",

    "hldemo1",

    "ht01accident", "ht02hazard", "ht03uplink", "ht04dampen", "ht05dorms", "ht07signal", "ht10focus", "ht11lasers",
    "ht12fubar", "ht91alien"
};

new const g_startTargets[][][] = {{"c1a2", "elestartmm"}, {"of2a4", "elestartmm"}};

new g_skills[][] = {"Easy", "Medium", "Hard"};

new const g_lobbyMaps[][] = {"ts_dojo"};
const vacantTimeout = 20 * 60;
new bool:g_isLobby = false;
new Float:g_advertDelay[33];
new g_lastHuman;

get_skill() {
    return clamp(get_cvar_num("skill"), 1, 3);
}

// Spawnable monsters: the lines of monsters.txt (game/classname, every game dll's monster_* exports, sorted by
// classname) whose game is loaded and whose resources are all precached, probed in load_monsters.
const maxMonsters = 256;
new g_monsterNames[maxMonsters][64]; // game/classname
new g_monsterGames[maxMonsters];
new g_monsters[maxMonsters][32];
new g_monsterModels[maxMonsters][64];
// crossplay leaves the game's model name in pev_model, precached under another path: reuse the index instead
new g_monsterModelIndexes[maxMonsters];
new Float:g_monsterMins[maxMonsters][3];
new Float:g_monsterMaxs[maxMonsters][3];
new g_numMonsters = 0;

// weapons(Choices) of valve.fgd/gearbox.fgd: classname, pev_weapons, name. A classname's rows are contiguous, the
// first is the default. Left out: 0 where Spawn replaces it (medic, male assassin), shocktrooper (Spawn forces 3).
new const g_weaponChoices[][][] = {
    {"monster_human_grunt", "3", "9mmAR + HG"},
    {"monster_human_grunt", "1", "9mmAR"},
    {"monster_human_grunt", "5", "9mmAR + GL"},
    {"monster_human_grunt", "8", "Shotgun"},
    {"monster_human_grunt", "10", "Shotgun + HG"},
    {"monster_human_grunt_ally", "3", "9mmAR + HG"},
    {"monster_human_grunt_ally", "0", "None"},
    {"monster_human_grunt_ally", "1", "9mmAR"},
    {"monster_human_grunt_ally", "5", "9mmAR + GL"},
    {"monster_human_grunt_ally", "8", "Shotgun"},
    {"monster_human_grunt_ally", "10", "Shotgun + HG"},
    {"monster_human_grunt_ally", "16", "Saw"},
    {"monster_human_medic_ally", "2", "9mm Handgun"},
    {"monster_human_medic_ally", "1", "Desert Eagle"},
    {"monster_human_medic_ally", "4", "Hypodermic Needle"},
    {"monster_human_torch_ally", "1", "Desert Eagle"},
    {"monster_human_torch_ally", "2", "Blow Torch"},
    {"monster_male_assassin", "3", "9mmAR + HG"},
    {"monster_male_assassin", "1", "9mmAR"},
    {"monster_male_assassin", "5", "9mmAR + GL"},
    {"monster_male_assassin", "8", "Sniper Rifle"}
};
new g_choiceFirst[maxMonsters];
new g_choiceCount[maxMonsters];
// Spawn sets the bodygroups from pev_weapons; the preview copies what the probe got
new g_choiceBody[sizeof(g_weaponChoices)];
new g_choiceSkin[sizeof(g_weaponChoices)];
new g_choice[33][maxMonsters]; // per player, the offset from g_choiceFirst

new g_cvarMonsters;
new bool:g_paused = false;

new g_castTeams[] = {1, 2, 0};
new g_teamNames[][] = {"default", "friend", "enemy"}; // by pev_team
new g_aimHud;
new g_monsterMenu[33] = {-1, ...}; // the shown monster menu: the aim HUD goes with it

// placing mode, per player
new g_placing[33] = {-1, ...};
new g_preview[33];
new Float:g_yaw[33];
new g_oldButtons[33];
new g_heldButtons[33];
new Float:g_placeOrigin[33][3];
new bool:g_placeValid[33];

new g_editing[33] = {-1, ...};
new const g_radii[] = {32, 64, 128, 192, 256};
new g_beamSprite;

// Created and spawned in the monster's game: from AMXX crossplay would create it in some default game, and from
// another game's context (CmdStart runs in the player's) crossplay refuses the Spawn. weapons -1: leave pev_weapons.
spawn_monster(monster, const Float:origin[3], const Float:angles[3], weapons) {
    return GameContext(g_monsterGames[monster], "spawn_in_context", monster, origin[0], origin[1], origin[2], angles[0], angles[1], angles[2], weapons);
}

public spawn_in_context(monster, Float:x, Float:y, Float:z, Float:pitch, Float:yaw, Float:roll, weapons) {
    new ent = engfunc(EngFunc_CreateNamedEntity, engfunc(EngFunc_AllocString, g_monsters[monster]));
    if(!pev_valid(ent))
        return 0;

    new Float:vec[3];
    vec[0] = x; vec[1] = y; vec[2] = z;
    engfunc(EngFunc_SetOrigin, ent, vec);
    vec[0] = pitch; vec[1] = yaw; vec[2] = roll;
    set_pev(ent, pev_angles, vec);
    if(weapons >= 0)
        set_pev(ent, pev_weapons, weapons);
    dllfunc(DLLFunc_Spawn, ent);
    return ent;
}

// After the load: IsPrecached first, so the probe's Spawn can't precache (Host_Error); read its model and bbox.
public load_monsters() {
    new f = fopen("monsters.txt", "rt");
    if(!f) {
        log_amx("monsters.txt not found");
        return;
    }

    new line[64], game[32];
    while(!feof(f) && g_numMonsters < maxMonsters) {
        fgets(f, line, 63);
        trim(line);
        new slash = contain(line, "/");
        if(slash <= 0)
            continue;

        new num = g_numMonsters;
        copy(game, min(slash, 31), line);
        copy(g_monsters[num], 31, line[slash + 1]);
        g_monsterGames[num] = GetGameIndex(game);
        if(g_monsterGames[num] < 0 || !IsPrecached(g_monsterGames[num], g_monsters[num]))
            continue;

        new ent = spawn_monster(num, Float:{0.0, 0.0, 0.0}, Float:{0.0, 0.0, 0.0}, -1);
        if(pev_valid(ent) &&(pev(ent, pev_flags) & (FL_MONSTER | FL_KILLME)) == FL_MONSTER) {
            copy(g_monsterNames[num], 63, line);
            pev(ent, pev_model, g_monsterModels[num], 63);
            g_monsterModelIndexes[num] = pev(ent, pev_modelindex);
            pev(ent, pev_mins, g_monsterMins[num]);
            pev(ent, pev_maxs, g_monsterMaxs[num]);
            if(g_monsterModelIndexes[num]) {
                probe_weapons(num);
                g_numMonsters++;
            }
        }
        if(pev_valid(ent))
            remove_monster(ent);
    }
    fclose(f);
}

probe_weapons(monster) {
    g_choiceCount[monster] = 0;
    for(new row = 0; row < sizeof(g_weaponChoices); row++) {
        if(!equal(g_weaponChoices[row][0], g_monsters[monster]))
            continue;

        if(!g_choiceCount[monster]++)
            g_choiceFirst[monster] = row;
        new ent = spawn_monster(monster, Float:{0.0, 0.0, 0.0}, Float:{0.0, 0.0, 0.0}, str_to_num(g_weaponChoices[row][1]));
        if(pev_valid(ent)) {
            g_choiceBody[row] = pev(ent, pev_body);
            g_choiceSkin[row] = pev(ent, pev_skin);
            remove_monster(ent);
        }
    }
}

// the player's weapons row for the monster, or -1
choice_row(player_id, monster) {
    return g_choiceCount[monster] ? g_choiceFirst[monster] + g_choice[player_id][monster] : -1;
}

// with whatever it owns or carries (garg's eye glow, ...); FL_KILLME, the engine frees them after the frame
kill_entity(ent) {
    set_pev(ent, pev_flags, pev(ent, pev_flags) | FL_KILLME);
}

remove_monster(ent) {
    new maxEntities = global_get(glb_maxEntities);
    for(new i = get_maxplayers() + 1; i < maxEntities; i++)
        if(i != ent && pev_valid(i) && (pev(i, pev_owner) == ent || pev(i, pev_aiment) == ent))
            kill_entity(i);
    kill_entity(ent);
}

public plugin_precache() {
    g_beamSprite = precache_model("valve/sprites/laserbeam.spr");
}

public plugin_init() {
    register_plugin("Coop Menu", __DATE__, "GoldSrc.one");

    register_clcmd("say coop", "coop_menu");
    register_clcmd("say /coop", "coop_menu");
    register_clcmd("say !coop", "coop_menu");

    g_cvarMonsters = register_cvar("coop_monsters", "0");
    register_forward(FM_Think, "think_pre");
    register_forward(FM_CmdStart, "cmd_start_pre");
    g_aimHud = CreateHudSyncObj();
    set_task(0.2, "show_aimed_monster", _, _, _, "b");

    set_task(0.0, "load_monsters");

    set_task(0.5, "draw_checkpoints", _, _, _, "b");

    new map[32];
    get_mapname(map, 31);
    for(new i = 0; i < sizeof(g_lobbyMaps); i++)
        if(equali(map, g_lobbyMaps[i]))
            g_isLobby = true;
    g_lastHuman = get_systime();

    fire_start_target(map);
}

fire_start_target(const map[]) {
    if(engfunc(EngFunc_FindEntityByString, -1, "classname", "fireanddie") > 0)
        return;

    for(new i = 0; i < sizeof(g_startTargets); i++) {
        if(!equali(map, g_startTargets[i][0]))
            continue;

        new ent = engfunc(EngFunc_FindEntityByString, -1, "targetname", g_startTargets[i][1]);
        if(ent > 0)
            dllfunc(DLLFunc_Use, ent, ent);
    }
}

public client_putinserver(player_id) {
    if(!g_isLobby || is_user_bot(player_id) || is_user_hltv(player_id))
        return;

    g_advertDelay[player_id] = 5.0;
    set_task(g_advertDelay[player_id], "advertise", player_id);
}

public advertise(player_id) {
    if(!is_user_connected(player_id))
        return;

    client_print(player_id, print_chat, "Say /coop to open the coop menu and choose a campaign to play.");
    g_advertDelay[player_id] *= 2.0;
    set_task(g_advertDelay[player_id], "advertise", player_id);
}

public EverySecond() {
    new players[32], num;
    get_players(players, num, "ch");
    if(num)
        g_lastHuman = get_systime();
    else if(!g_isLobby && get_systime() - g_lastHuman >= vacantTimeout)
        server_cmd("changelevel %s", g_lobbyMaps[random(sizeof(g_lobbyMaps))]);
}

public client_disconnected(player_id) {
    remove_task(player_id);
    stop_placing(player_id);
    arrayset(g_choice[player_id], 0, maxMonsters);
    g_editing[player_id] = -1;
    g_monsterMenu[player_id] = -1;
}

bool:is_admin(player_id) {
    return (get_user_flags(player_id) & ADMIN_CVAR) != 0;
}

public coop_menu(player_id) {
    remove_task(player_id);
    if(!is_user_connected(player_id))
        return PLUGIN_HANDLED;

    new menu = menu_create("Coop menu", "coop_menu_handler");
    menu_additem(menu, "Teleport to player");
    menu_additem(menu, "Change level");
    new skill[64];
    format(skill, 63, "Change skill (now: %s) and restart", g_skills[get_skill() - 1]);
    menu_additem(menu, skill);
    // only admins get item 4, and they always get item 3
    if(can_use_monsters(player_id))
        menu_additem(menu, "Monsters");
    if(is_admin(player_id)) {
        menu_additem(menu, get_cvar_num("sv_cheats") ? "Cheats: on" : "Cheats: off");
        menu_additem(menu, "Checkpoints");
    }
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
    if(item == 3 && can_use_monsters(player_id))
        monster_menu(player_id);
    if(item == 4 && is_admin(player_id)) {
        new cheats = !get_cvar_num("sv_cheats");
        set_cvar_num("sv_cheats", cheats);
        ANNOUNCE(player_id, "%s has %s cheats", cheats ? "enabled" : "disabled");
    }
    if(item == 5 && is_admin(player_id))
        checkpoints_menu(player_id);
    return PLUGIN_HANDLED;
}

// Exit in a submenu goes one level up (not on a disconnect or map change, which exit too).
submenu_display(player_id, menu) {
    if(!is_user_connected(player_id)) {
        menu_destroy(menu);
        return;
    }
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
        if(item == MENU_EXIT && is_user_connected(player_id))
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
        if(item == MENU_EXIT && is_user_connected(player_id))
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
        if(item == MENU_EXIT && is_user_connected(player_id))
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
    new menu = menu_create("Change skill and restart", "skill_menu_handler");
    for(new i = 0; i < sizeof(g_skills); i++)
        menu_additem(menu, g_skills[i]);
    submenu_display(player_id, menu);
}

public skill_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    if(item < 0) {
        if(item == MENU_EXIT && is_user_connected(player_id))
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new playerName[64];
    get_user_name(player_id, playerName, 64);
    new menuTitle[256];
    format(menuTitle, 256, "Change skill to %s (now %s) and restart? %s has started the vote.", g_skills[item], g_skills[get_skill() - 1], playerName);
    g_voteValue = item + 1;
    vote_menu(player_id, menuTitle, "change_skill");
    return PLUGIN_HANDLED;
}

public change_skill() {
    ANNOUNCE(g_votePlayerId, "%s has changed the skill to %s and restarted the level", g_skills[g_voteValue - 1]);
    set_cvar_num("skill", g_voteValue);
    // the game reads skill when the level loads; restart also clears the save (visited levels, globals)
    server_cmd("restart");
}

// admins always; everyone else once an admin enables it for everyone
bool:can_use_monsters(player_id) {
    return is_admin(player_id) || get_pcvar_num(g_cvarMonsters) != 0;
}

// item order is the action; only admins get the toggle (the last item)
monster_menu(player_id) {
    new menu = menu_create("Monsters", "monster_menu_handler");
    menu_additem(menu, g_paused ? "Resume AI" : "Pause AI");
    menu_additem(menu, "Spawn a monster");
    menu_additem(menu, "Set relationship to friend");
    menu_additem(menu, "Set relationship to enemy");
    menu_additem(menu, "Set relationship to default");
    menu_additem(menu, "Delete a monster");
    if(is_admin(player_id))
        menu_additem(menu, get_pcvar_num(g_cvarMonsters) ? "Disable monster menu for everyone" : "Enable monster menu for everyone");
    g_monsterMenu[player_id] = menu;
    submenu_display(player_id, menu);
}

public monster_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    g_monsterMenu[player_id] = -1; // the id gets reused
    if(item < 0) {
        if(item == MENU_EXIT && is_user_connected(player_id))
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }

    if(!can_use_monsters(player_id)) {
        client_print(player_id, print_chat, "The monster menu is for admins only.");
        return PLUGIN_HANDLED;
    }

    if(item == 0) {
        g_paused = !g_paused;
        ANNOUNCE(player_id, "%s has %s the monster AI", g_paused ? "paused" : "resumed");
    }
    if(item == 1) {
        spawn_menu(player_id, 0);
        return PLUGIN_HANDLED;
    }
    if(item >= 2 && item <= 4) {
        new hit = aimed_monster(player_id);
        if(hit) {
            new classname[32];
            pev(hit, pev_classname, classname, 31);
            set_pev(hit, pev_team, g_castTeams[item - 2]);
            client_print(player_id, print_chat, "set %s %d relationship to %s", classname, hit, g_teamNames[g_castTeams[item - 2]]);
        }
    }
    if(item == 6 && is_admin(player_id)) {
        new enabled = !get_pcvar_num(g_cvarMonsters);
        set_pcvar_num(g_cvarMonsters, enabled);
        ANNOUNCE(player_id, "%s has %s the monster menu for everyone", enabled ? "enabled" : "disabled");
    }
    if(item == 5) {
        new hit = aimed_monster(player_id);
        if(hit) {
            new classname[32];
            pev(hit, pev_classname, classname, 31);
            remove_monster(hit);
            client_print(player_id, print_chat, "deleted %s %d", classname, hit);
        }
    }
    monster_menu(player_id);
    return PLUGIN_HANDLED;
}

public think_pre(ent) {
    if(!g_paused || ent <= get_maxplayers() || !pev_valid(ent) || !(pev(ent, pev_flags) & FL_MONSTER))
        return FMRES_IGNORED;

    // the engine clears nextthink before the think; keep polling, and don't let physics carry them on
    set_pev(ent, pev_velocity, Float:{0.0, 0.0, 0.0});
    set_pev(ent, pev_avelocity, Float:{0.0, 0.0, 0.0});
    set_pev(ent, pev_nextthink, get_gametime() + 0.1);
    return FMRES_SUPERCEDE;
}

eye_ray(player_id, Float:angles[3], Float:start[3], Float:end[3]) {
    new Float:ofs[3], Float:dir[3];
    pev(player_id, pev_origin, start);
    pev(player_id, pev_view_ofs, ofs);
    angle_vector(angles, ANGLEVECTOR_FORWARD, dir);
    for(new i = 0; i < 3; i++) {
        start[i] += ofs[i];
        end[i] = start[i] + dir[i] * 8192.0;
    }
}

// the aimed monster, or 0
trace_monster(player_id) {
    new Float:angles[3], Float:start[3], Float:end[3];
    pev(player_id, pev_v_angle, angles);
    eye_ray(player_id, angles, start, end);
    engfunc(EngFunc_TraceLine, start, end, DONT_IGNORE_MONSTERS, player_id, 0);
    new hit = get_tr2(0, TR_pHit);
    if(hit > get_maxplayers() && pev_valid(hit) && (pev(hit, pev_flags) & FL_MONSTER))
        return hit;
    return 0;
}

aimed_monster(player_id) {
    new hit = trace_monster(player_id);
    if(!hit)
        client_print(player_id, print_chat, "Please aim at the monster.");
    return hit;
}

// while the monster menu is open: what monster is under the crosshair
public show_aimed_monster() {
    for(new player_id = 1; player_id <= get_maxplayers(); player_id++) {
        new menu, newmenu;
        if(g_monsterMenu[player_id] < 0 || !is_user_alive(player_id) || !player_menu_info(player_id, menu, newmenu) || newmenu != g_monsterMenu[player_id])
            continue;

        new hit = trace_monster(player_id);
        if(!hit)
            continue;

        new classname[32], Float:health;
        pev(hit, pev_classname, classname, 31);
        pev(hit, pev_health, health);
        new team = pev(hit, pev_team);
        new teamName[16];
        if(team >= 0 && team < sizeof(g_teamNames))
            copy(teamName, 15, g_teamNames[team]);
        else
            num_to_str(team, teamName, 15);
        set_hudmessage(team == 1 ? 0 : 255, team == 2 ? 0 : 255, team ? 0 : 255, -1.0, 0.55, 0, 0.0, 0.3, 0.0, 0.0, -1);
        ShowSyncHudMsg(player_id, g_aimHud, "%s #%d^nhealth %.0f, %s", classname, hit, health, teamName);
    }
}

spawn_menu(player_id, page) {
    if(!is_user_connected(player_id))
        return;

    if(!g_numMonsters) {
        client_print(player_id, print_chat, "No monsters available on this level.");
        monster_menu(player_id);
        return;
    }

    new menu = menu_create("Spawn a monster^n\dLMB: spawn, RMB: rotate", "spawn_menu_handler");
    for(new i = 0; i < g_numMonsters; i++) {
        new row = choice_row(player_id, i);
        if(row < 0) {
            menu_additem(menu, g_monsterNames[i]);
            continue;
        }

        new name[96];
        format(name, 95, "%s (%s)", g_monsterNames[i], g_weaponChoices[row][2]);
        menu_additem(menu, name);
    }
    menu_setprop(menu, MPROP_EXITNAME, "Back");
    menu_display(player_id, menu, page);
}

public spawn_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    if(item < 0) {
        // going up (or the list got replaced) ends the placing
        stop_placing(player_id);
        if(item == MENU_EXIT && is_user_connected(player_id))
            monster_menu(player_id);
        return PLUGIN_HANDLED;
    }

    if(!can_use_monsters(player_id)) {
        client_print(player_id, print_chat, "The monster menu is for admins only.");
        return PLUGIN_HANDLED;
    }
    if(!is_user_alive(player_id))
        client_print(player_id, print_chat, "You need to be alive.");
    else {
        // the one being placed again: its next weapons
        if(g_placing[player_id] == item && g_choiceCount[item])
            g_choice[player_id][item] = (g_choice[player_id][item] + 1) % g_choiceCount[item];
        start_placing(player_id, item);
    }
    spawn_menu(player_id, item / 7);
    return PLUGIN_HANDLED;
}

start_placing(player_id, monster) {
    new preview = g_preview[player_id];
    if(!preview) {
        preview = engfunc(EngFunc_CreateNamedEntity, engfunc(EngFunc_AllocString, "info_target"));
        if(!pev_valid(preview))
            return;

        set_pev(preview, pev_solid, SOLID_NOT);
        set_pev(preview, pev_movetype, MOVETYPE_NOCLIP);
        set_pev(preview, pev_rendermode, kRenderTransTexture);
        set_pev(preview, pev_renderamt, 128.0);
        g_preview[player_id] = preview;
    }
    set_pev(preview, pev_model, g_monsterModels[monster]);
    set_pev(preview, pev_modelindex, g_monsterModelIndexes[monster]);
    // without a size it links as a point on the floor surface, often in the solid leaf below: out of every PVS, never sent
    engfunc(EngFunc_SetSize, preview, g_monsterMins[monster], g_monsterMaxs[monster]);
    new row = choice_row(player_id, monster);
    set_pev(preview, pev_body, row >= 0 ? g_choiceBody[row] : 0);
    set_pev(preview, pev_skin, row >= 0 ? g_choiceSkin[row] : 0);
    set_pev(preview, pev_sequence, 0);
    set_pev(preview, pev_animtime, get_gametime());
    set_pev(preview, pev_framerate, 1.0);
    set_pev(preview, pev_effects, EF_NODRAW); // until it has a position

    g_placing[player_id] = monster;
    g_placeValid[player_id] = false;
    g_oldButtons[player_id] = pev(player_id, pev_button);
}

stop_placing(player_id) {
    if(g_placing[player_id] >= 0)
        g_heldButtons[player_id] = g_oldButtons[player_id] & (IN_ATTACK | IN_ATTACK2);
    g_placing[player_id] = -1;
    if(g_preview[player_id]) {
        if(pev_valid(g_preview[player_id]))
            kill_entity(g_preview[player_id]);
        g_preview[player_id] = 0;
    }
}

public cmd_start_pre(player_id, uc) {
    new buttons = get_uc(uc, UC_Buttons);
    if(g_heldButtons[player_id]) {
        // the attack that spawned stays stripped until released, or the weapon fires into the new monster
        g_heldButtons[player_id] &= buttons;
        set_uc(uc, UC_Buttons, buttons & ~g_heldButtons[player_id]);
    }

    new monster = g_placing[player_id];
    if(monster < 0)
        return FMRES_IGNORED;

    if(!is_user_alive(player_id) || !can_use_monsters(player_id)) {
        stop_placing(player_id);
        return FMRES_IGNORED;
    }

    // own edge detection: the stripped buttons never reach pev_button
    new pressed = buttons & ~g_oldButtons[player_id];
    g_oldButtons[player_id] = buttons;
    set_uc(uc, UC_Buttons, buttons & ~(IN_ATTACK | IN_ATTACK2));

    if(pressed & IN_ATTACK2)
        g_yaw[player_id] = float((floatround(g_yaw[player_id]) + 90) % 360);

    // where hull 2 stops, with the monster's bbox bottom on the hull's bottom
    new Float:angles[3], Float:start[3], Float:end[3];
    get_uc(uc, UC_ViewAngles, angles);
    eye_ray(player_id, angles, start, end);
    engfunc(EngFunc_TraceHull, start, end, DONT_IGNORE_MONSTERS, HULL_LARGE, player_id, 0);
    if(!get_tr2(0, TR_AllSolid)) {
        get_tr2(0, TR_vecEndPos, g_placeOrigin[player_id]);
        g_placeOrigin[player_id][2] -= 36.0 + g_monsterMins[monster][2];
        g_placeValid[player_id] = true;
    }
    if(!g_placeValid[player_id])
        return FMRES_IGNORED;

    angles[0] = 0.0;
    angles[1] = g_yaw[player_id];
    angles[2] = 0.0;
    new preview = g_preview[player_id];
    set_pev(preview, pev_origin, g_placeOrigin[player_id]); // noclip: the engine relinks it every frame
    set_pev(preview, pev_angles, angles);
    set_pev(preview, pev_effects, 0);

    if(pressed & IN_ATTACK) {
        new row = choice_row(player_id, monster);
        new ent = spawn_monster(monster, g_placeOrigin[player_id], angles, row >= 0 ? str_to_num(g_weaponChoices[row][1]) : -1);
        if(pev_valid(ent)) {
            client_print(player_id, print_chat, "spawned %s %d", g_monsterNames[monster], ent);
        }
        stop_placing(player_id);
    }
    return FMRES_IGNORED;
}

// equip.txt entry of checkpoint 0 (map start) or i + 1: (keep) inherits the previous one
format_equip(out[], len, const prefix[], checkpoint) {
    new level = equip_get(checkpoint);
    format(out, len, "%s: %s", prefix, level == -1 ? "(keep)" : g_equipNames[level]);
}

cycle_equip(checkpoint) {
    new level = equip_get(checkpoint);
    equip_set(checkpoint, level == EQUIP_LEVELS - 1 ? -1 : level + 1);
}

checkpoints_menu(player_id) {
    new title[64];
    format(title, 63, "Checkpoints^n\dRespawn equipment now: %s", g_equipNames[equip_current()]);
    new menu = menu_create(title, "checkpoints_menu_handler");
    new count = checkpoint_count(), reached = checkpoint_reached();
    for(new i = 0; i < count; i++) {
        new name[32];
        format(name, 31, i <= reached ? "Checkpoint %d (reached)" : "Checkpoint %d", i + 1);
        menu_additem(menu, name);
    }
    menu_additem(menu, "New checkpoint");
    new equip[48];
    format_equip(equip, 47, "Map start equipment", 0);
    menu_additem(menu, equip);
    submenu_display(player_id, menu);
}

public checkpoints_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    if(item < 0) {
        if(item == MENU_EXIT && is_user_connected(player_id))
            coop_menu(player_id);
        return PLUGIN_HANDLED;
    }
    if(!is_admin(player_id))
        return PLUGIN_HANDLED;

    if(item < checkpoint_count()) {
        checkpoint_menu(player_id, item);
        return PLUGIN_HANDLED;
    }
    if(item > checkpoint_count()) {
        cycle_equip(0);
        checkpoints_menu(player_id);
        return PLUGIN_HANDLED;
    }

    // New checkpoint
    new i = -1;
    if(is_user_alive(player_id) && (i = set_checkpoint_here(player_id, checkpoint_count(), 64)) < 0)
        client_print(player_id, print_chat, "There are too many checkpoints.");
    if(i < 0) {
        checkpoints_menu(player_id);
        return PLUGIN_HANDLED;
    }
    checkpoint_menu(player_id, i);
    return PLUGIN_HANDLED;
}

// the index, -1 when full or dead
set_checkpoint_here(player_id, i, radius) {
    if(!is_user_alive(player_id)) {
        client_print(player_id, print_chat, "You need to be alive.");
        return -1;
    }

    new Float:origin[3], Float:angles[3];
    pev(player_id, pev_origin, origin);
    pev(player_id, pev_v_angle, angles);
    return checkpoint_set(i, origin, angles[1], radius, (pev(player_id, pev_flags) & FL_DUCKING) != 0);
}

swap_equip(a, b) {
    new level = equip_get(a);
    equip_set(a, equip_get(b));
    equip_set(b, level);
}

checkpoint_menu(player_id, i) {
    new Float:origin[3], Float:yaw, radius, bool:ducking;
    checkpoint_get(i, origin, yaw, radius, ducking);
    new title[32], radiusItem[32];
    format(title, 31, "Checkpoint %d", i + 1);
    format(radiusItem, 31, "Change radius (now %d)", radius);
    new menu = menu_create(title, "checkpoint_menu_handler");
    menu_additem(menu, "Teleport to checkpoint");
    menu_additem(menu, "Set current position");
    menu_additem(menu, radiusItem);
    menu_additem(menu, "Move earlier");
    menu_additem(menu, "Move later");
    new equip[48];
    format_equip(equip, 47, "Equipment", i + 1);
    menu_additem(menu, equip);
    menu_additem(menu, "Delete");
    g_editing[player_id] = i;
    submenu_display(player_id, menu);
}

public checkpoint_menu_handler(player_id, menu, item) {
    menu_destroy(menu);
    new i = g_editing[player_id];
    g_editing[player_id] = -1;
    if(item < 0) {
        if(item == MENU_EXIT && is_user_connected(player_id))
            checkpoints_menu(player_id);
        return PLUGIN_HANDLED;
    }
    if(!is_admin(player_id))
        return PLUGIN_HANDLED;
    // another admin has deleted it meanwhile
    new count = checkpoint_count();
    if(i < 0 || i >= count) {
        checkpoints_menu(player_id);
        return PLUGIN_HANDLED;
    }

    new Float:origin[3], Float:yaw, radius, bool:ducking;
    checkpoint_get(i, origin, yaw, radius, ducking);
    if(item == 0) {
        if(is_user_alive(player_id))
            checkpoint_teleport(player_id, i);
        else
            client_print(player_id, print_chat, "You need to be alive.");
    }
    if(item == 1)
        set_checkpoint_here(player_id, i, radius);
    if(item == 2) {
        new next = 0;
        for(new r = 0; r < sizeof(g_radii); r++)
            if(g_radii[r] == radius)
                next = (r + 1) % sizeof(g_radii);
        checkpoint_set(i, origin, yaw, g_radii[next], ducking);
    }
    // the equip entries (checkpoint + 1) move along
    if(item == 3 && i > 0) {
        checkpoint_swap(i, i - 1);
        swap_equip(i + 1, i);
        i--;
    }
    if(item == 4 && i < count - 1) {
        checkpoint_swap(i, i + 1);
        swap_equip(i + 1, i + 2);
        i++;
    }
    if(item == 6) {
        checkpoint_delete(i);
        for(new j = i + 1; j < count; j++)
            equip_set(j, equip_get(j + 1));
        equip_set(count, -1);
        checkpoints_menu(player_id);
        return PLUGIN_HANDLED;
    }
    if(item == 5)
        cycle_equip(i + 1);
    checkpoint_menu(player_id, i);
    return PLUGIN_HANDLED;
}

write_vec(const Float:vec[3]) {
    for(new i = 0; i < 3; i++)
        write_coord(floatround(vec[i]));
}

// the rest of TE_BEAMPOINTS and TE_BEAMCYLINDER: green, 0.5 s (the redraw interval)
write_beam_tail() {
    write_short(g_beamSprite);
    write_byte(0); // framestart
    write_byte(0); // framerate
    write_byte(5); // life in 0.1's
    write_byte(10); // width
    write_byte(0); // noise
    write_byte(0); // red
    write_byte(255); // green
    write_byte(0); // blue
    write_byte(255); // brightness
    write_byte(0); // speed
}

// the checkpoint being edited: a line from the center towards the yaw, the radius long, and the ring
public draw_checkpoints() {
    new count = checkpoint_count();
    for(new player_id = 1; player_id <= get_maxplayers(); player_id++) {
        new i = g_editing[player_id];
        if(i < 0 || i >= count || !is_user_connected(player_id))
            continue;

        new Float:origin[3], Float:yaw, radius, bool:ducking;
        checkpoint_get(i, origin, yaw, radius, ducking);
        new Float:end[3];
        end[0] = origin[0] + float(radius) * floatcos(yaw, degrees);
        end[1] = origin[1] + float(radius) * floatsin(yaw, degrees);
        end[2] = origin[2];
        message_begin(MSG_ONE_UNRELIABLE, SVC_TEMPENTITY, _, player_id);
        write_byte(TE_BEAMPOINTS);
        write_vec(origin);
        write_vec(end);
        write_beam_tail();
        message_end();

        // the ring grows by the axis' height above the center per second: the radius over the life
        end[0] = origin[0];
        end[1] = origin[1];
        end[2] = origin[2] + float(radius) / 0.5;
        message_begin(MSG_ONE_UNRELIABLE, SVC_TEMPENTITY, _, player_id);
        write_byte(TE_BEAMCYLINDER);
        write_vec(origin);
        write_vec(end);
        write_beam_tail();
        message_end();
    }
}
