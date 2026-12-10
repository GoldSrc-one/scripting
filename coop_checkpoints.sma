#include <amxmodx>
#include <fakemeta>
#include <fakemeta_util>

#include "crossplay"
#include "coop_checkpoints"

// Checkpoints of this map, in order, from the lines "mapname x y z yaw radius ducking [targetname]"
new const g_cpFile[] = "coop_checkpoints.txt";
new const g_model[] = "models/checkpoint.mdl";
// the games that have a sound/checkpoint/<game>.wav
new const g_sounds[][] = {"action", "cstrike", "dmc", "dod", "gearbox", "pvk", "rewolf", "ricochet", "tfc", "ts", "valve", "wantedsp"};

new Float:g_cpOrigin[maxCheckpoints][3];
new Float:g_cpYaw[maxCheckpoints];
new g_cpRadius[maxCheckpoints];
new bool:g_cpDucking[maxCheckpoints];
new g_cpTargetname[maxCheckpoints][32];
new bool:g_cpOn[maxCheckpoints];
new g_cpEnt[maxCheckpoints];
new g_numCp = 0;
new g_reached = -1;
new bool:g_editing[33];

public plugin_natives() {
    register_library("coop_checkpoints");
    register_native("checkpoint_count", "native_count");
    register_native("checkpoint_reached", "native_reached");
    register_native("checkpoint_get", "native_get");
    register_native("checkpoint_set", "native_set");
    register_native("checkpoint_swap", "native_swap");
    register_native("checkpoint_delete", "native_delete");
    register_native("checkpoint_teleport", "native_teleport");
    register_native("checkpoint_set_reached", "native_set_reached");
    register_native("checkpoint_editing", "native_editing");
}

public client_disconnected(player_id) {
    g_editing[player_id] = false;
}

public plugin_precache() {
    precache_model(g_model);
    load_checkpoints();
    if(g_numCp) {
        new sound[48];
        for(new i = 0; i < sizeof(g_sounds); i++) {
            format(sound, 47, "sound/checkpoint/%s.wav", g_sounds[i]);
            precache_generic(sound);
        }
    }
}

public plugin_init() {
    register_plugin("Coop Checkpoints", __DATE__, "GoldSrc.one");
    sync_markers();
    set_task(0.2, "check_checkpoints", _, _, _, "b");
}

load_checkpoints() {
    new f = fopen(g_cpFile, "rt");
    if(!f)
        return;

    new map[32], line[160], name[32], x[16], y[16], z[16], yaw[16], radius[8], ducking[4];
    get_mapname(map, 31);
    while(!feof(f) && g_numCp < maxCheckpoints) {
        fgets(f, line, 159);
        new targetname[32];
        if(parse(line, name, 31, x, 15, y, 15, z, 15, yaw, 15, radius, 7, ducking, 3, targetname, 31) < 6 || !equali(name, map))
            continue;

        g_cpOrigin[g_numCp][0] = str_to_float(x);
        g_cpOrigin[g_numCp][1] = str_to_float(y);
        g_cpOrigin[g_numCp][2] = str_to_float(z);
        g_cpYaw[g_numCp] = str_to_float(yaw);
        g_cpRadius[g_numCp] = str_to_num(radius);
        g_cpDucking[g_numCp] = str_to_num(ducking) != 0;
        g_cpTargetname[g_numCp] = targetname;
        g_numCp++;
    }
    fclose(f);
}

save_checkpoints() {
    new tmp = fopen("coop_checkpoints.tmp", "wt");
    if(!tmp) {
        log_amx("cannot write coop_checkpoints.tmp");
        return;
    }

    new map[32], line[160], name[32];
    get_mapname(map, 31);
    new f = fopen(g_cpFile, "rt");
    if(f) {
        while(!feof(f)) {
            fgets(f, line, 159);
            trim(line);
            if(parse(line, name, 31) && !equali(name, map))
                fprintf(tmp, "%s^n", line);
        }
        fclose(f);
    }
    for(new i = 0; i < g_numCp; i++) {
        fprintf(tmp, "%s %.0f %.0f %.0f %.0f %d %d", map, g_cpOrigin[i][0], g_cpOrigin[i][1], g_cpOrigin[i][2], g_cpYaw[i], g_cpRadius[i], g_cpDucking[i]);
        if(g_cpTargetname[i][0])
            fprintf(tmp, " ^"%s^"", g_cpTargetname[i]);
        fprintf(tmp, "^n");
    }
    fclose(tmp);

    delete_file(g_cpFile);
    rename_file("coop_checkpoints.tmp", g_cpFile, 1);
}

public create_marker() {
    return fm_create_entity("info_target");
}

sync_markers() {
    for(new i = 0; i < maxCheckpoints; i++) {
        if(i >= g_numCp && !g_cpEnt[i])
            break;
        sync_marker(i);
    }
}

sync_marker(i) {
    new ent = g_cpEnt[i];
    if(!ent) {
        ent = GameContext(GetEntityOwner(0), "create_marker");
        if(!pev_valid(ent))
            return;
        g_cpEnt[i] = ent;
        set_pev(ent, pev_classname, "coop_checkpoint");
        ClassnameChanged(ent);
        engfunc(EngFunc_SetModel, ent, g_model);
    }

    if(i >= g_numCp) {
        set_pev(ent, pev_effects, EF_NODRAW);
        set_pev(ent, pev_targetname, "");
        return;
    }

    set_pev(ent, pev_targetname, g_cpTargetname[i]);
    new Float:origin[3];
    origin = g_cpOrigin[i];
    origin[2] -= g_cpDucking[i] ? 17.0 : 35.0;
    engfunc(EngFunc_SetOrigin, ent, origin);
    new Float:angles[3];
    angles[1] = g_cpYaw[i];
    set_pev(ent, pev_angles, angles);
    new sequence = 0;
    for(new r = 0; r < sizeof(cpRadii); r++)
        if(cpRadii[r] == g_cpRadius[i])
            sequence = r + 1;
    set_pev(ent, pev_sequence, sequence);

    if(i <= g_reached) {
        set_pev(ent, pev_framerate, 0.0);
        set_pev(ent, pev_frame, 0.0);
        set_pev(ent, pev_renderfx, kRenderFxNone);
        set_pev(ent, pev_rendermode, kRenderTransTexture);
        set_pev(ent, pev_renderamt, 120.0);
    } else {
        new Float:framerate;
        pev(ent, pev_framerate, framerate);
        if(framerate == 0.0) {
            set_pev(ent, pev_framerate, 1.0);
            set_pev(ent, pev_animtime, get_gametime());
        }
        set_pev(ent, pev_renderfx, kRenderFxLightMultiplier);
        set_pev(ent, pev_iuser4, 50);
        set_pev(ent, pev_rendermode, kRenderNormal);
        set_pev(ent, pev_renderamt, 255.0);
    }

    set_pev(ent, pev_effects, g_cpTargetname[i][0] ? EF_NODRAW : 0);
}

recompute_reached() {
    g_reached = -1;
    for(new i = 0; i < g_numCp; i++)
        if(g_cpOn[i])
            g_reached = i;
    sync_markers();
}

bool:has_sound(const game[]) {
    for(new i = 0; i < sizeof(g_sounds); i++)
        if(equal(game, g_sounds[i]))
            return true;
    return false;
}

checkpoint_sound(player_id, game[], len) {
    new owner = GetEntityOwner(player_id);
    if(owner < 0) {
        copy(game, len, "valve");
        return;
    }
    GetGameName(owner, game, len);
    if(has_sound(game))
        return;

    new dir[32];
    GetGameConfigDir(owner, dir, 31);
    if(has_sound(dir))
        copy(game, len, dir);
    else
        copy(game, len, equal(game, "czero", 5) ? "cstrike" : "valve");
}

public check_checkpoints() {
    for(new player_id = 1; player_id <= get_maxplayers(); player_id++) {
        if(!is_user_alive(player_id) || g_editing[player_id])
            continue;

        new Float:origin[3];
        pev(player_id, pev_origin, origin);
        for(new i = g_numCp - 1; i > g_reached; i--) {
            if(g_cpTargetname[i][0])
                continue;
            new Float:dx = origin[0] - g_cpOrigin[i][0], Float:dy = origin[1] - g_cpOrigin[i][1];
            if(dx * dx + dy * dy > float(g_cpRadius[i] * g_cpRadius[i]) || floatabs(origin[2] - g_cpOrigin[i][2]) > 36.0)
                continue;

            g_cpOn[i] = true;
            recompute_reached();
            new name[64], game[32];
            get_user_name(player_id, name, 63);
            checkpoint_sound(player_id, game, 31);
            client_cmd(0, "spk checkpoint/%s", game);
            log_message("Player %s has reached checkpoint %d", name, i + 1);
            client_print(0, print_chat, "Player %s has reached checkpoint %d", name, i + 1);
            break;
        }
    }
}

public TargetUse(entity, activator, caller, USE_TYPE:useType, float:value) {
    for(new i = 0; i < g_numCp; i++) {
        if(g_cpEnt[i] != entity || !g_cpTargetname[i][0])
            continue;

        new bool:on = g_cpOn[i];
        if(useType == USE_TYPE:USE_TOGGLE)
            on = !on;
        else if(useType == USE_TYPE:USE_ON || useType == USE_TYPE:USE_OFF)
            on = useType == USE_TYPE:USE_ON;
        else if(useType == USE_TYPE:USE_SET)
            on = Float:value != 0.0;
        if(on != g_cpOn[i]) {
            g_cpOn[i] = on;
            recompute_reached();
            log_message("Checkpoint %d (%s) turned %s", i + 1, g_cpTargetname[i], on ? "on" : "off");
        }
        break;
    }
    return PLUGIN_CONTINUE;
}

public PostPlayerSpawn(player_id) {
    if(g_reached >= 0)
        put_at_checkpoint(player_id, g_reached);
}

put_at_checkpoint(player_id, i) {
    set_pev(player_id, pev_flags, (pev(player_id, pev_flags) & ~FL_DUCKING) | (g_cpDucking[i] ? FL_DUCKING : 0));
    new Float:origin[3];
    origin = g_cpOrigin[i];
    origin[2] += 1.0;
    engfunc(EngFunc_SetOrigin, player_id, origin);
    set_pev(player_id, pev_velocity, Float:{0.0, 0.0, 0.0});
    new Float:angles[3];
    angles[1] = g_cpYaw[i];
    set_pev(player_id, pev_angles, angles);
    set_pev(player_id, pev_v_angle, angles);
    set_pev(player_id, pev_fixangle, 1);
}

bool:valid_index(index, count) {
    if(index >= 0 && index < count)
        return true;
    log_error(AMX_ERR_NATIVE, "Invalid checkpoint index %d (count %d)", index, g_numCp);
    return false;
}

public native_count(plugin_id, argc) {
    return g_numCp;
}

public native_reached(plugin_id, argc) {
    return g_reached;
}

// (index, Float:origin[3], &Float:yaw, &radius, &bool:ducking, targetname[], targetnameLen)
public native_get(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_index(i, g_numCp))
        return 0;

    set_array_f(2, g_cpOrigin[i], 3);
    set_float_byref(3, g_cpYaw[i]);
    set_param_byref(4, g_cpRadius[i]);
    set_param_byref(5, g_cpDucking[i]);
    set_string(6, g_cpTargetname[i], get_param(7));
    return 1;
}

// (index, const Float:origin[3], Float:yaw, radius, bool:ducking, const targetname[])
public native_set(plugin_id, argc) {
    new i = get_param(1);
    if(i == g_numCp && g_numCp >= maxCheckpoints)
        return -1;
    if(!valid_index(i, g_numCp + 1))
        return -1;

    get_array_f(2, g_cpOrigin[i], 3);
    g_cpYaw[i] = get_param_f(3);
    g_cpRadius[i] = get_param(4);
    g_cpDucking[i] = get_param(5) != 0;
    get_string(6, g_cpTargetname[i], 31);
    if(i == g_numCp) {
        g_cpOn[i] = false;
        g_numCp++;
    }
    sync_marker(i);
    save_checkpoints();
    return i;
}

swap_slots(a, b) {
    new Float:origin[3];
    origin = g_cpOrigin[a];
    g_cpOrigin[a] = g_cpOrigin[b];
    g_cpOrigin[b] = origin;
    new Float:f = g_cpYaw[a];
    g_cpYaw[a] = g_cpYaw[b];
    g_cpYaw[b] = f;
    new n = g_cpRadius[a];
    g_cpRadius[a] = g_cpRadius[b];
    g_cpRadius[b] = n;
    new bool:flag = g_cpDucking[a];
    g_cpDucking[a] = g_cpDucking[b];
    g_cpDucking[b] = flag;
    new targetname[32];
    targetname = g_cpTargetname[a];
    g_cpTargetname[a] = g_cpTargetname[b];
    g_cpTargetname[b] = targetname;
    flag = g_cpOn[a];
    g_cpOn[a] = g_cpOn[b];
    g_cpOn[b] = flag;
    n = g_cpEnt[a];
    g_cpEnt[a] = g_cpEnt[b];
    g_cpEnt[b] = n;
}

// (a, b)
public native_swap(plugin_id, argc) {
    new a = get_param(1), b = get_param(2);
    if(!valid_index(a, g_numCp) || !valid_index(b, g_numCp))
        return;

    swap_slots(a, b);
    recompute_reached();
    sync_marker(a);
    sync_marker(b);
    save_checkpoints();
}

// (index)
public native_delete(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_index(i, g_numCp))
        return;

    for(new j = i; j < g_numCp - 1; j++)
        swap_slots(j, j + 1);
    g_numCp--;
    g_cpOn[g_numCp] = false;
    recompute_reached();
    sync_markers();
    save_checkpoints();
}

// (player, index)
public native_teleport(plugin_id, argc) {
    new i = get_param(2);
    if(valid_index(i, g_numCp))
        put_at_checkpoint(get_param(1), i);
}

// (index, bool:reached)
public native_set_reached(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_index(i, g_numCp))
        return;

    new bool:reached = get_param(2) != 0;
    if(reached)
        g_cpOn[i] = true;
    else
        for(new j = i; j < g_numCp; j++)
            g_cpOn[j] = false;
    recompute_reached();
    log_message("Checkpoint %d set %s", i + 1, reached ? "reached" : "not reached");
}

// (player, bool:editing)
public native_editing(plugin_id, argc) {
    new player_id = get_param(1);
    if(player_id >= 1 && player_id <= 32)
        g_editing[player_id] = get_param(2) != 0;
}
