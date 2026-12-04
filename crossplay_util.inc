#if defined _crossplay_util_included
    #endinput
#endif
#define _crossplay_util_included

#include <fakemeta>
#include "crossplay"


/**
 * Is the current map a deathmatch map (including fy maps)?
 *
 * @return               "true" for deathmatch/fy maps and "false" for teamplay and non-fy maps.
 */
stock bool:IsMapDeathmatchOrFy() {
    if(GetEntityOwner(0) == GetGameIndex("cstrike")) {
        new mapname[64];
        get_mapname(mapname, 64);
        if(equal(mapname, "fy_", 3) && !equal(mapname, "fy_nuketown"))
            return true;
    }

    return IsMapDeathmatch();
}

// fakemeta's pdata natives add linuxdiff and need the owner's GameContext, use crossplay.inc's accessors
#define get_pdata_int(%1) use_GetPDataInt32_instead(%1)
#define set_pdata_int(%1) use_SetPDataInt32_instead(%1)
#define get_pdata_float(%1) use_Float_GetPDataInt32_instead(%1)
#define set_pdata_float(%1) use_SetPDataInt32_instead(%1)
#define get_pdata_bool(%1) use_GetPDataInt8_instead(%1)
#define set_pdata_bool(%1) use_SetPDataInt8_instead(%1)
#define get_pdata_byte(%1) use_GetPDataInt8_instead(%1)
#define set_pdata_byte(%1) use_SetPDataInt8_instead(%1)

// no accessor for these
#define get_pdata_ent(%1) no_crossplay_accessor_yet(%1)
#define set_pdata_ent(%1) no_crossplay_accessor_yet(%1)
#define get_pdata_short(%1) no_crossplay_accessor_yet(%1)
#define set_pdata_short(%1) no_crossplay_accessor_yet(%1)
#define get_pdata_vector(%1) no_crossplay_accessor_yet(%1)
#define set_pdata_vector(%1) no_crossplay_accessor_yet(%1)
#define get_pdata_ehandle(%1) no_crossplay_accessor_yet(%1)
#define set_pdata_ehandle(%1) no_crossplay_accessor_yet(%1)
