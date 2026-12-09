#include <amxmodx>
#include <fakemeta>
#include <fakemeta_util>

#include "crossplay"
#include "crossplay_util"
#include "coop_checkpoints"
#include "coop_equip"

new g_valve = -1;
new g_gearbox = -1;
new g_dmc = -1;
new g_cstrike = -1;
new g_tfc = -1;
new g_dod = -1;
new g_rewolf = -1;

new g_CBaseEntity_armor_allowed;
new g_CBaseEntity_maxarmor;
new g_tfc_grenade_offsets[3];
new g_CBasePlayer_m_iQuakeWeapon;
new g_CBasePlayer_m_iQuakeItems;
new g_table_game[MAX_GAMES]; // the game whose tables a game uses (bshift -> valve)

#include "pickups_gen"

new const g_file[] = "coop_equip.txt";
new g_cpEquip[maxCheckpoints + 1] = {-1, ...}; // [0] the map start, [i + 1] checkpoint i
new g_carried = EQUIP_PISTOL;
new bool:g_coop;

new g_player;
new g_level;
new bool:g_suppress;
new bool:g_equip[MAX_PLAYERS + 1]; // equip on the next think

public plugin_natives() {
    register_library("coop_equip");
    register_native("equip_get", "native_get");
    register_native("equip_set", "native_set");
    register_native("equip_current", "native_current");
}

public plugin_init() {
    register_plugin("Coop Equip", __DATE__, "GoldSrc.one");
    load_equip();

    new Float:coop;
    global_get(glb_coop, coop);
    g_coop = coop != 0.0;
    if(!g_coop)
        return;

    // the level of the previous map, when it changelevel2'd here
    new carry[48], map[32], carryMap[32], level[8];
    get_localinfo("coop_equip", carry, 47);
    set_localinfo("coop_equip", "");
    get_mapname(map, 31);
    if(parse(carry, carryMap, 31, level, 7) == 2 && equali(carryMap, map))
        g_carried = clamp(str_to_num(level), 0, EQUIP_LEVELS - 1);

    g_valve = GetGameIndex("valve");
    g_gearbox = GetGameIndex("gearbox");
    g_dmc = GetGameIndex("dmc");
    g_cstrike = GetGameIndex("cstrike");
    g_tfc = GetGameIndex("tfc");
    g_dod = GetGameIndex("dod");
    g_rewolf = GetGameIndex("rewolf");
    if(g_tfc != -1) {
        g_CBaseEntity_armor_allowed = GetMemberOffset(g_tfc, "CBaseEntity", "armor_allowed");
        g_CBaseEntity_maxarmor = GetMemberOffset(g_tfc, "CBaseEntity", "maxarmor");
        new grenades[][] = {"no_grenades_1", "no_grenades_2", "ammo_detpack"};
        for(new i = 0; i < sizeof grenades; i++)
            g_tfc_grenade_offsets[i] = GetMemberOffset(g_tfc, "CBaseEntity", grenades[i]);
    }
    if(g_dmc != -1) {
        g_CBasePlayer_m_iQuakeWeapon = GetMemberOffset(g_dmc, "CBasePlayer", "m_iQuakeWeapon");
        g_CBasePlayer_m_iQuakeItems = GetMemberOffset(g_dmc, "CBasePlayer", "m_iQuakeItems");
    }
    for(new iGame = 0; iGame < GetNumGames(); iGame++) {
        new configDir[32];
        GetGameConfigDir(iGame, configDir, 31);
        g_table_game[iGame] = equal(configDir, "bshift") ? g_valve : GetGameIndex(configDir);
        if(g_table_game[iGame] == -1)
            g_table_game[iGame] = iGame;
    }

    // a game dll's ChangeLevel is changelevel2 unless the landmark is NULL (only the MP intermission), which fakemeta
    // can't tell from ""; the console changelevel/map/restart never get here and start over at Pistol
    register_forward(FM_ChangeLevel, "ChangeLevelPre", 0);
    register_forward(FM_CreateNamedEntity, "CreateNamedEntityPre", 0);
    register_forward(FM_PlayerPreThink, "PlayerPreThinkPre", 0);
}

public ChangeLevelPre(const s1[], const s2[]) {
    new carry[48];
    format(carry, 47, "%s %d", s1, current_level());
    set_localinfo("coop_equip", carry);
    return FMRES_IGNORED;
}

current_level() {
    for(new j = min(checkpoint_reached() + 1, maxCheckpoints); j >= 0; j--)
        if(g_cpEquip[j] != -1)
            return g_cpEquip[j];
    return g_carried;
}

level_by_name(const name[]) {
    for(new i = 0; i < EQUIP_LEVELS; i++)
        if(equali(name, g_equipNames[i]))
            return i;
    return -1;
}

load_equip() {
    new f = fopen(g_file, "rt");
    if(!f)
        return;

    new map[32], line[128], name[32], cp[8], level[16];
    get_mapname(map, 31);
    while(!feof(f)) {
        fgets(f, line, 127);
        if(parse(line, name, 31, cp, 7, level, 15) < 3 || !equali(name, map))
            continue;

        new i = str_to_num(cp);
        if(i >= 0 && i <= maxCheckpoints)
            g_cpEquip[i] = level_by_name(level);
    }
    fclose(f);
}

// the other maps' lines as they are, then this map's
save_equip() {
    new tmp = fopen("coop_equip.tmp", "wt");
    if(!tmp) {
        log_amx("cannot write coop_equip.tmp");
        return;
    }

    new map[32], line[128], name[32];
    get_mapname(map, 31);
    new f = fopen(g_file, "rt");
    if(f) {
        while(!feof(f)) {
            fgets(f, line, 127);
            trim(line);
            if(parse(line, name, 31) && !equali(name, map))
                fprintf(tmp, "%s^n", line);
        }
        fclose(f);
    }
    for(new i = 0; i <= maxCheckpoints; i++)
        if(g_cpEquip[i] != -1)
            fprintf(tmp, "%s %d %s^n", map, i, g_equipNames[g_cpEquip[i]]);
    fclose(tmp);

    delete_file(g_file);
    rename_file("coop_equip.tmp", g_file, 1);
}

bool:valid_checkpoint(i) {
    if(i >= 0 && i <= maxCheckpoints)
        return true;
    log_error(AMX_ERR_NATIVE, "Invalid checkpoint %d", i);
    return false;
}

// (checkpoint)
public native_get(plugin_id, argc) {
    new i = get_param(1);
    return valid_checkpoint(i) ? g_cpEquip[i] : -1;
}

// (checkpoint, level)
public native_set(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_checkpoint(i))
        return;
    g_cpEquip[i] = clamp(get_param(2), -1, EQUIP_LEVELS - 1);
    save_equip();
}

public native_current(plugin_id, argc) {
    return current_level();
}

// --- equipping ---

category(game, const name[]) {
    for(new i = 0; i < get_game_categories(game); i++)
        if(equal(get_game_category(game, i), name))
            return i;
    return -1;
}

category_items(game, const name[]) {
    new c = category(game, name);
    return c == -1 ? 0 : get_game_category_items(game, c);
}

give(const classname[], times = 3, bool:remove = false) {
    for(new i = 0; i < times; i++) {
        new ent = fm_give_item(g_player, classname);
        if(ent > 0 && remove)
            fm_remove_entity(ent);
    }
}

give_random(game, const name[], bool:remove = false) {
    new n = category_items(game, name);
    if(n)
        give(get_game_category_item(game, category(game, name), random(n)), remove ? 1 : 3, remove);
}

// Light: one of smgs and shotguns together
give_light(game, bool:remove = false) {
    new smgs = category_items(game, "smgs"), shotguns = category_items(game, "shotguns");
    if(!smgs && !shotguns)
        return;

    new pick = random(smgs + shotguns);
    new item[32];
    if(pick < smgs)
        copy(item, 31, get_game_category_item(game, category(game, "smgs"), pick));
    else
        copy(item, 31, get_game_category_item(game, category(game, "shotguns"), pick - smgs));
    give(item, remove ? 1 : 3, remove);
}

// Heavy: one of each category, Full: everything
give_heavy(game, bool:remove = false) {
    for(new c = 0; c < get_game_categories(game); c++) {
        new n = get_game_category_items(game, c);
        if(g_level == EQUIP_FULL)
            for(new i = 0; i < n; i++)
                give(get_game_category_item(game, c, i), remove ? 1 : 3, remove);
        else if(n)
            give(get_game_category_item(game, c, random(n)), remove ? 1 : 3, remove);
    }
}

Float:armor_fraction() {
    return g_level == EQUIP_FULL ? 1.0 : 0.5;
}

tfc_class() {
    new class = pev(g_player, pev_playerclass) - 1;
    return class >= 0 && class < e_tfc_melee ? class : -1;
}

tfc_grenades(class) {
    switch(class) {
        case 1: return 1;
        case 3: return 3;
    }
    return 2;
}

// during the spawn, what the game may hand out itself (the rest it gets from equip)
bool:allowed(game, const classname[]) {
    if(game == g_dod) {
        if(g_level >= EQUIP_MELEE && (equal(classname, "weapon_amerknife") || equal(classname, "weapon_gerknife") || equal(classname, "weapon_spade")))
            return true;
        return g_level >= EQUIP_PISTOL && (equal(classname, "weapon_colt") || equal(classname, "weapon_luger") || equal(classname, "weapon_webley"));
    }

    if(game == g_tfc) {
        if(equal(classname, "tf_weapon_axe") || equal(classname, "tf_weapon_medikit") || equal(classname, "tf_weapon_knife") || equal(classname, "tf_weapon_spanner"))
            return g_level >= EQUIP_MELEE;

        // the class's guns, weakest first: Pistol the first, Light the first two
        new class = tfc_class();
        if(class == -1)
            return false;
        new guns = g_level - EQUIP_MELEE;
        for(new i = tfc_grenades(class); i < get_game_category_items(g_tfc, class) && guns > 0; i++, guns--) {
            if(equal(classname, get_game_category_item(g_tfc, class, i))) {
                client_cmd(g_player, "use %s", classname); // its default weapon may be gone; the last allowed wins
                return true;
            }
        }
    }
    return false;
}

public PrePlayerSpawn(player_id) {
    if(!g_coop)
        return;

    new owner = GetEntityOwner(player_id);
    if(owner == -1)
        return;

    g_player = player_id;
    g_level = current_level();
    new game = g_table_game[owner];
    if(game == g_dod)
        g_suppress = g_level < EQUIP_LIGHT;
    else if(game == g_tfc)
        g_suppress = g_level < EQUIP_HEAVY;
    else
        g_suppress = game == g_valve || game == g_gearbox || game == g_cstrike;
}

public CreateNamedEntityPre(iClassname) {
    if(!g_suppress)
        return FMRES_IGNORED;

    new classname[32];
    fm_eng_get_string(iClassname, classname, 31);
    if(!equal(classname, "weapon_", 7) && !equal(classname, "ammo_", 5) && !equal(classname, "tf_weapon_", 10))
        return FMRES_IGNORED;

    if(allowed(g_table_game[GetEntityOwner(g_player)], classname))
        return FMRES_IGNORED;

    forward_return(FMV_CELL, FM_NULLENT);
    return FMRES_SUPERCEDE;
}

public PostPlayerSpawn(player_id) {
    if(!g_coop || player_id != g_player)
        return;

    g_suppress = false;
    new owner = GetEntityOwner(player_id);
    // not is_user_alive: amxx counts the player in game only after ClientPutInServer, which does the first spawn
    new Float:health;
    pev(player_id, pev_health, health);
    if(owner == -1 || pev(player_id, pev_deadflag) != DEAD_NO || health <= 0.0 || pev(player_id, pev_iuser1))
        return;

    g_equip[player_id] = true;
}

public PlayerPreThinkPre(player_id) {
    if(!g_equip[player_id])
        return FMRES_IGNORED;

    g_player = player_id;
    g_level = current_level();
    g_equip[player_id] = false;
    GameContext(GetEntityOwner(player_id), "equip");
    return FMRES_IGNORED;
}

public client_disconnected(player_id) {
    g_equip[player_id] = false;
}

public equip() {
    new game = g_table_game[GetEntityOwner(g_player)];
    if(game == g_tfc)
        equip_tfc();
    else if(game == g_dmc)
        equip_dmc();
    else if(game == g_valve || game == g_gearbox || game == g_cstrike)
        equip_weapons(game);
}

equip_weapons(game) {
    if(g_level == EQUIP_NAKED && game != g_cstrike)
        set_pev(g_player, pev_weapons, pev(g_player, pev_weapons) & ~(1 << 31)); // the suit

    if(g_level >= EQUIP_HEAVY) {
        give_heavy(game);
        if(game == g_cstrike)
            fm_give_item(g_player, "item_assaultsuit");
        set_pev(g_player, pev_armorvalue, 100.0 * armor_fraction());
        return;
    }

    if(g_level >= EQUIP_MELEE)
        give_random(game, "melee");
    if(g_level >= EQUIP_PISTOL)
        give_random(game, "pistols");
    if(g_level >= EQUIP_LIGHT)
        give_light(game);
}

// the guns were filtered in the spawn; grenades, detpack and armor are counters
equip_tfc() {
    if(g_level >= EQUIP_HEAVY) {
        set_pev(g_player, pev_armortype, Float:GetPDataInt32(g_player, g_CBaseEntity_armor_allowed));
        set_pev(g_player, pev_armorvalue, Float:GetPDataInt32(g_player, g_CBaseEntity_maxarmor) * armor_fraction());
        return;
    }

    for(new i = 0; i < sizeof g_tfc_grenade_offsets; i++)
        SetPDataInt32(g_player, g_tfc_grenade_offsets[i], 0);
    set_pev(g_player, pev_armorvalue, 0.0);
}

const dmcAxe = 1 << 0;
const dmcShotgun = 1 << 1;

// weapons are item bits there: touched, then removed like equip.sma does
equip_dmc() {
    // the spawn gives the axe and the shotgun as bits; the weapon follows on the client's next update
    if(g_level < EQUIP_PISTOL) {
        new keep = g_level == EQUIP_MELEE ? dmcAxe : 0;
        SetPDataInt32(g_player, g_CBasePlayer_m_iQuakeItems, GetPDataInt32(g_player, g_CBasePlayer_m_iQuakeItems) & ~((dmcAxe | dmcShotgun) & ~keep));
        SetPDataInt32(g_player, g_CBasePlayer_m_iQuakeWeapon, keep);
        return;
    }
    if(g_level < EQUIP_LIGHT)
        return;

    if(g_level >= EQUIP_HEAVY)
        give_heavy(g_dmc, true);
    else
        give_light(g_dmc, true);

    give("item_shells", 3, true);
    give("item_spikes", 3, true);
    give("item_rockets", 3, true);
    give("item_cells", 3, true);
    if(g_level >= EQUIP_HEAVY) {
        give("item_armor1", 1, true);
        set_pev(g_player, pev_armorvalue, 100.0 * armor_fraction());
    }
}
