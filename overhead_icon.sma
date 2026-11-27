#include <amxmodx>
#include <fakemeta>

#include "crossplay"

const Float:g_tick = 0.05;
const Float:g_life = 1.0;
const g_zoffset = 45;

new g_sprite;
new g_dod = -1;
new bool:g_coop;
new bool:g_dm;
new g_inPack[33];
new Float:g_expire[33][33];

public plugin_precache() {
    register_plugin("Overhead icon", __DATE__, "GoldSrc.one");
    g_sprite = precache_model("sprites/teammate.spr");
}

public plugin_init() {
    new Float:coop;
    global_get(glb_coop, coop);
    g_coop = coop != 0.0;
    g_dm = !g_coop && IsMapDeathmatch();
    g_dod = GetGameIndex("dod");
    register_forward(FM_AddToFullPack, "AddToFullPackPost", 1);
    if(!g_dm)
        set_task(g_tick, "tick", _, _, _, "b");
}

public client_putinserver(id) {
    for(new i = 0; i <= 32; i++)
        g_expire[id][i] = 0.0;
}

public AddToFullPackPost(es, e, ent, host, hostflags, player, pSet) {
    if(!player || !get_orig_retval())
        return FMRES_IGNORED;

    g_inPack[host] |= 1 << (ent & 31);
    if(g_coop)
        set_es(es, ES_Team, 1);
    else if(g_dm && ent != host)
        set_es(es, ES_Team, 0);

    return FMRES_IGNORED;
}

public tick() {
    new Float:now = get_gametime();
    new maxPlayers = get_maxplayers();
    for(new viewer = 1; viewer <= maxPlayers; viewer++) {
        new inPack = g_inPack[viewer];
        g_inPack[viewer] = 0;

        if(!is_user_connected(viewer) || is_user_bot(viewer) || !is_user_alive(viewer) || pev(viewer, pev_iuser1) || GetEntityOwner(viewer) == g_dod)
            continue;

        new team = pev(viewer, pev_team);
        if(!team && !g_coop)
            continue;

        for(new subject = 1; subject <= maxPlayers; subject++) {
            if(subject == viewer || !(inPack & (1 << (subject & 31))) || g_expire[viewer][subject] >= now + g_tick)
                continue;

            if(!is_user_alive(subject) || (!g_coop && pev(subject, pev_team) != team))
                continue;

            message_begin(MSG_ONE_UNRELIABLE, SVC_TEMPENTITY, _, viewer);
            write_byte(TE_PLAYERATTACHMENT);
            write_byte(subject);
            write_coord(g_zoffset);
            write_short(g_sprite);
            write_short(floatround(g_life * 10.0));
            message_end();

            g_expire[viewer][subject] = now + g_life;
        }
    }
}
