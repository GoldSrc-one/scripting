#include <amxmodx>
#include <fakemeta>

#include "crossplay"
#include "coop_checkpoints"

// Checkpoints of this map, in order, from the lines "mapname x y z yaw radius ducking" of coop_checkpoints.txt. Once a player
// gets near one past g_reached (2D radius, z within the hull), everyone spawning spawns there. coop_menu edits them.
new const g_cpFile[] = "coop_checkpoints.txt";
new Float:g_cpOrigin[maxCheckpoints][3];
new Float:g_cpYaw[maxCheckpoints];
new g_cpRadius[maxCheckpoints];
new bool:g_cpDucking[maxCheckpoints];
new g_numCp = 0;
new g_reached = -1;

public plugin_natives() {
    register_library("coop_checkpoints");
    register_native("checkpoint_count", "native_count");
    register_native("checkpoint_reached", "native_reached");
    register_native("checkpoint_get", "native_get");
    register_native("checkpoint_set", "native_set");
    register_native("checkpoint_swap", "native_swap");
    register_native("checkpoint_delete", "native_delete");
    register_native("checkpoint_teleport", "native_teleport");
}

public plugin_init() {
    register_plugin("Coop Checkpoints", __DATE__, "GoldSrc.one");
    load_checkpoints();
    set_task(0.2, "check_checkpoints", _, _, _, "b");
}

load_checkpoints() {
    new f = fopen(g_cpFile, "rt");
    if(!f)
        return;

    new map[32], line[128], name[32], x[16], y[16], z[16], yaw[16], radius[8], ducking[4];
    get_mapname(map, 31);
    while(!feof(f) && g_numCp < maxCheckpoints) {
        fgets(f, line, 127);
        if(parse(line, name, 31, x, 15, y, 15, z, 15, yaw, 15, radius, 7, ducking, 3) < 6 || !equali(name, map))
            continue;

        g_cpOrigin[g_numCp][0] = str_to_float(x);
        g_cpOrigin[g_numCp][1] = str_to_float(y);
        g_cpOrigin[g_numCp][2] = str_to_float(z);
        g_cpYaw[g_numCp] = str_to_float(yaw);
        g_cpRadius[g_numCp] = str_to_num(radius);
        g_cpDucking[g_numCp] = str_to_num(ducking) != 0;
        g_numCp++;
    }
    fclose(f);
}

// the other maps' lines as they are, then this map's
save_checkpoints() {
    new tmp = fopen("coop_checkpoints.tmp", "wt");
    if(!tmp) {
        log_amx("cannot write coop_checkpoints.tmp");
        return;
    }

    new map[32], line[128], name[32];
    get_mapname(map, 31);
    new f = fopen(g_cpFile, "rt");
    if(f) {
        while(!feof(f)) {
            fgets(f, line, 127);
            trim(line);
            if(parse(line, name, 31) && !equali(name, map))
                fprintf(tmp, "%s^n", line);
        }
        fclose(f);
    }
    for(new i = 0; i < g_numCp; i++)
        fprintf(tmp, "%s %.0f %.0f %.0f %.0f %d %d^n", map, g_cpOrigin[i][0], g_cpOrigin[i][1], g_cpOrigin[i][2], g_cpYaw[i], g_cpRadius[i], g_cpDucking[i]);
    fclose(tmp);

    delete_file(g_cpFile);
    rename_file("coop_checkpoints.tmp", g_cpFile, 1);
}

public check_checkpoints() {
    for(new player_id = 1; player_id <= get_maxplayers(); player_id++) {
        if(!is_user_alive(player_id))
            continue;

        new Float:origin[3];
        pev(player_id, pev_origin, origin);
        for(new i = g_numCp - 1; i > g_reached; i--) {
            new Float:dx = origin[0] - g_cpOrigin[i][0], Float:dy = origin[1] - g_cpOrigin[i][1];
            if(dx * dx + dy * dy > float(g_cpRadius[i] * g_cpRadius[i]) || floatabs(origin[2] - g_cpOrigin[i][2]) > 36.0)
                continue;

            g_reached = i;
            new name[64];
            get_user_name(player_id, name, 63);
            client_cmd(0, "spk ^"checkpoint reached^"");
            log_message("Player %s has reached checkpoint %d", name, i + 1);
            client_print(0, print_chat, "Player %s has reached checkpoint %d", name, i + 1);
            break;
        }
    }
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

// (index, Float:origin[3], &Float:yaw, &radius, &bool:ducking)
public native_get(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_index(i, g_numCp))
        return 0;

    set_array_f(2, g_cpOrigin[i], 3);
    set_float_byref(3, g_cpYaw[i]);
    set_param_byref(4, g_cpRadius[i]);
    set_param_byref(5, g_cpDucking[i]);
    return 1;
}

// (index, const Float:origin[3], Float:yaw, radius, bool:ducking)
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
    if(i == g_numCp)
        g_numCp++;
    save_checkpoints();
    return i;
}

// (a, b)
public native_swap(plugin_id, argc) {
    new a = get_param(1), b = get_param(2);
    if(!valid_index(a, g_numCp) || !valid_index(b, g_numCp))
        return;

    new Float:origin[3];
    origin = g_cpOrigin[a];
    g_cpOrigin[a] = g_cpOrigin[b];
    g_cpOrigin[b] = origin;
    new Float:yaw = g_cpYaw[a];
    g_cpYaw[a] = g_cpYaw[b];
    g_cpYaw[b] = yaw;
    new radius = g_cpRadius[a];
    g_cpRadius[a] = g_cpRadius[b];
    g_cpRadius[b] = radius;
    new bool:ducking = g_cpDucking[a];
    g_cpDucking[a] = g_cpDucking[b];
    g_cpDucking[b] = ducking;
    save_checkpoints();
}

// (index)
public native_delete(plugin_id, argc) {
    new i = get_param(1);
    if(!valid_index(i, g_numCp))
        return;

    for(new j = i; j < g_numCp - 1; j++) {
        g_cpOrigin[j] = g_cpOrigin[j + 1];
        g_cpYaw[j] = g_cpYaw[j + 1];
        g_cpRadius[j] = g_cpRadius[j + 1];
        g_cpDucking[j] = g_cpDucking[j + 1];
    }
    g_numCp--;
    if(g_reached >= i)
        g_reached--;
    save_checkpoints();
}

// (player, index)
public native_teleport(plugin_id, argc) {
    new i = get_param(2);
    if(valid_index(i, g_numCp))
        put_at_checkpoint(get_param(1), i);
}
