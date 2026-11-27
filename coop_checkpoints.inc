/**
 * Checkpoints of the current map, owned by coop_checkpoints.amxx: once a player reaches one, everyone spawning spawns
 * there. Edits go through these natives (they save coop_checkpoints.txt), so other plugins never hold a copy.
 */
#if defined _coop_checkpoints_included
    #endinput
#endif
#define _coop_checkpoints_included
#pragma reqlib coop_checkpoints

const maxCheckpoints = 16;

native checkpoint_count();

// the last reached one, -1 for none
native checkpoint_reached();

native checkpoint_get(index, Float:origin[3], &Float:yaw, &radius, &bool:ducking);

// index == checkpoint_count() appends; returns the index, -1 when full
native checkpoint_set(index, const Float:origin[3], Float:yaw, radius, bool:ducking);

native checkpoint_swap(a, b);

native checkpoint_delete(index);

// placed as a respawn there would be
native checkpoint_teleport(player, index);
