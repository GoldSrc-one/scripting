/**
 * Checkpoints of the current map, owned by coop_checkpoints.amxx
 * Edits go through these natives (persisted in coop_checkpoints.txt)
 */
#if defined _coop_checkpoints_included
    #endinput
#endif
#define _coop_checkpoints_included
#pragma reqlib coop_checkpoints

const maxCheckpoints = 16;

stock const cpRadii[] = {32, 64, 128, 192, 256};

native checkpoint_count();

// the highest one that is on, -1 for none
native checkpoint_reached();

native checkpoint_get(index, Float:origin[3], &Float:yaw, &radius, &bool:ducking, targetname[], targetnameLen);

native checkpoint_set(index, const Float:origin[3], Float:yaw, radius, bool:ducking, const targetname[]);

native checkpoint_swap(a, b);

native checkpoint_delete(index);

native checkpoint_teleport(player, index);

native checkpoint_set_reached(index, bool:reached);

native checkpoint_editing(player, bool:editing);
