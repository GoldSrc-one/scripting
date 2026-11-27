/**
 * Coop respawn equipment, owned by coop_equip.amxx: coop_equip.txt's "mapname checkpoint level" lines, checkpoint 0 being
 * the map start and N "Checkpoint N" of coop_checkpoints. A spawn gets the entry of the last reached checkpoint that
 * has one, else the level carried over changelevel2, else Pistol. Edits go through these natives (they save coop_equip.txt).
 */
#if defined _coop_equip_included
    #endinput
#endif
#define _coop_equip_included
#pragma reqlib coop_equip

enum {
    EQUIP_NAKED,
    EQUIP_SUIT,
    EQUIP_MELEE,
    EQUIP_PISTOL,
    EQUIP_LIGHT,
    EQUIP_HEAVY,
    EQUIP_FULL,
    EQUIP_LEVELS
};

stock const g_equipNames[EQUIP_LEVELS][] = {"Naked", "Suit", "Melee", "Pistol", "Light", "Heavy", "Full"};

// this map's entry for the checkpoint, -1 for none
native equip_get(checkpoint);

// level -1 removes the entry
native equip_set(checkpoint, level);

// what the next spawn gets
native equip_current();
