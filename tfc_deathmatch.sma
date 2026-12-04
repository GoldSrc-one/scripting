#include <amxmodx>
#include <fakemeta>
#include <fakemeta_util>

#include "crossplay"
#include "crossplay_util"

new g_tfc;
new g_tfc_grenade_offsets[3];

new bool:g_active = true;

public plugin_init() {
    register_plugin("TFC deathmatch", __DATE__, "GoldSrc.one");

    g_active = IsMapDeathmatchOrFy();
    if(!g_active)
        return;

    g_tfc = GetGameIndex("tfc");
    if(g_tfc == -1)
        return;

    new grenades[][] = {"no_grenades_1", "no_grenades_2", "ammo_detpack"};
    for(new i = 0; i < sizeof grenades; i++)
        g_tfc_grenade_offsets[i] = GetMemberOffset(g_tfc, "CBaseEntity", grenades[i]);

    register_forward(FM_CreateNamedEntity, "CreateNamedEntityPre", 0);
}

new bool:g_suppress_equip;
new g_player_id;

public PrePlayerSpawn(player_id) {
    if(!g_active)
        return;

    if(GetEntityOwner(player_id) != g_tfc)
        return;
    
    g_suppress_equip = true;
    g_player_id = player_id;
}

public PostPlayerSpawn(player_id) {
    if(!g_active)
        return;

    g_suppress_equip = false;

    if(GetEntityOwner(player_id) != g_tfc)
        return;

    //remove grenades and detpack
    for(new i = 0; i < sizeof g_tfc_grenade_offsets; i++)
        SetPDataInt32(player_id, g_tfc_grenade_offsets[i], 0);

    //remove armor
    set_pev(player_id, pev_armorvalue, 0.0);
}

public CreateNamedEntityPre(iClassname) {
    if(!g_suppress_equip)
        return FMRES_IGNORED;

    new classname[32];
    fm_eng_get_string(iClassname, classname, 32);

    if(!equal(classname, "tf_weapon_", 10)) {
        return FMRES_IGNORED;
    }

    if(equal(classname, "tf_weapon_axe") || equal(classname, "tf_weapon_medikit") || equal(classname, "tf_weapon_knife") || equal(classname, "tf_weapon_spanner")) {
        return FMRES_HANDLED;
    }

    if(equal(classname, "tf_weapon_shotgun") || equal(classname, "tf_weapon_tranq") || equal(classname, "tf_weapon_railgun") ||
        (pev(g_player_id, pev_playerclass) == 2 && equal(classname, "tf_weapon_ng"))) {
        client_cmd(g_player_id, "use %s", classname);
        return FMRES_HANDLED;
    }

    forward_return(FMV_CELL, FM_NULLENT);
    return FMRES_SUPERCEDE;
}