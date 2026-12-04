#include <amxmodx>
#include <fakemeta>
#include <fakemeta_util>
#include "crossplay"
#include "crossplay_util"

new g_tfc = -1;
new g_cstrike = -1;
new g_dod = -1;
new g_map_owner = -1;

new g_CBasePlayer_m_bIsVIP;
new g_CHostage_m_hTargetEnt;
new g_CBasePlayer_HasObject;
new g_CObject_m_iTeam;
new g_CControlPoint_m_iTeam;
new g_CControlPoint_m_bAlliesCantTouch;
new g_CAreaCapture_m_nOwningTeam;
new g_CAreaCapture_m_bAlliesCanCap;
new g_CAreaCapture_m_bRequiresObject;

new bool:g_as_map = false;
new bool:g_cs_map = false;
new bool:g_de_map = false;

new bool:g_cz2 = false;
new g_czFreeFlags[2][3];
new g_czCarryFlags[2][3];
new g_czCapFlags[2][6];

new g_player_goals[33];
const MAX_GLOBAL_GOALS = 64;
new g_global_goals[MAX_GLOBAL_GOALS];
new bool:g_goal_watcher[33];
new g_beam_sprite;

public plugin_precache() {
    register_plugin("Bot goal", __DATE__, "GoldSrc.one");
    register_forward(FM_KeyValue, "KeyValuePre");

    register_clcmd("say goal", "watch_goal");
    register_clcmd("say /goal", "watch_goal");
    register_clcmd("say !goal", "watch_goal");
    g_beam_sprite = precache_model("sprites/lgtning.spr");  
}

const g_goal_think_task = 2000;
const g_goal_watch_task = 3000;
const Float:g_goal_watch_interval = 0.5;

public plugin_init() {
    set_task(g_goal_watch_interval, "goal_watch_think", g_goal_watch_task, _, _, "b");

    new mapname[64];
    get_mapname(mapname, 64);
    
    g_tfc = GetGameIndex("tfc");
    g_cstrike = GetGameIndex("cstrike");
    g_dod = GetGameIndex("dod");
    g_map_owner = GetEntityOwner(0);

    if(g_cstrike != -1) {
        g_CBasePlayer_m_bIsVIP = GetMemberOffset(g_cstrike, "CBasePlayer", "m_bIsVIP");
        g_CHostage_m_hTargetEnt = GetMemberOffset(g_cstrike, "CHostage", "m_hTargetEnt");
    }
    if(g_dod != -1) {
        g_CBasePlayer_HasObject = GetMemberOffset(g_dod, "CBasePlayer", "HasObject");
        g_CObject_m_iTeam = GetMemberOffset(g_dod, "CObject", "m_iTeam");
        g_CControlPoint_m_iTeam = GetMemberOffset(g_dod, "CControlPoint", "m_iTeam");
        g_CControlPoint_m_bAlliesCantTouch = GetMemberOffset(g_dod, "CControlPoint", "m_bAlliesCantTouch");
        g_CAreaCapture_m_nOwningTeam = GetMemberOffset(g_dod, "CAreaCapture", "m_nOwningTeam");
        g_CAreaCapture_m_bAlliesCanCap = GetMemberOffset(g_dod, "CAreaCapture", "m_bAlliesCanCap");
        g_CAreaCapture_m_bRequiresObject = GetMemberOffset(g_dod, "CAreaCapture", "m_bRequiresObject");
    }

    if(g_map_owner == g_cstrike || g_map_owner == g_tfc || g_map_owner == g_dod)
        set_task(1.0, "goal_think", g_goal_think_task, _, _, "b");

    if(g_map_owner == g_cstrike) {
        g_as_map = equal(mapname, "as_", 3) != 0;
        g_cs_map = equal(mapname, "cs_", 3) != 0;
        g_de_map = equal(mapname, "de_", 3) != 0;
    }

    if(g_map_owner == g_tfc) {        
        if(equal(mapname, "cz2")) {
            g_cz2 = true;

            new numFreeFlags[2];
            new numCarryFlags[2];
            new numCapFlags[2];
            new flag;
            while((flag = engfunc(EngFunc_FindEntityByString, flag, "model", "models/flag.mdl"))) {
                new team = 2 - pev(flag, pev_skin);
                if(team < 0 || team >= 2)
                    continue;

                new classname[32];
                pev(flag, pev_classname, classname, 32);

                if(equal(classname, "info_tfgoal")) {
                    g_czFreeFlags[team][numFreeFlags[team]++] = flag;
                    continue;
                }
                if(equal(classname, "item_tfgoal")) {
                    g_czCarryFlags[team][numCarryFlags[team]++] = flag;
                    continue;
                }
                if(equal(classname, "info_tfgoal_timer")) {
                    g_czCapFlags[team][numCapFlags[team]++] = flag;
                    continue;
                }
            }
        }
    }
}

GetEntityCenter(entity, Float:center[3]) {
    new Float:mins[3];
    new Float:maxs[3];
    pev(entity, pev_mins, mins);
    pev(entity, pev_maxs, maxs);
    pev(entity, pev_origin, center);
    center[0] += (mins[0] + maxs[0]) / 2;
    center[1] += (mins[1] + maxs[1]) / 2;
    center[2] += (mins[2] + maxs[2]) / 2;
}

new g_new_goal;
public CreateGoalInContext() {
    g_new_goal = fm_create_entity("info_target");
}

CreateGoal() {
    g_new_goal = 0;
    GameContext(GetEntityOwner(0), "CreateGoalInContext");
    set_pev(g_new_goal, pev_classname, "bot_goal");
    ClassnameChanged(g_new_goal);
    return g_new_goal;
}

public TargetUse(entity, activator, caller, USE_TYPE:useType, float:value) {
    server_print("TargetUse");

    new classname[32];
    pev(entity, pev_classname, classname, 32);
    if(equal(classname, "bot_goal")){
        if(useType == USE_TYPE:USE_TOGGLE || useType == USE_TYPE:USE_OFF || (useType == USE_TYPE:USE_SET && !value)) {
            set_pev(entity, pev_classname, "bot_goal_disabled");
            ClassnameChanged(entity);
            server_print("bot_goal disabled!");
        }
    }
    else if(equal(classname, "bot_goal_disabled")){
        if(useType == USE_TYPE:USE_TOGGLE || useType == USE_TYPE:USE_ON || (useType == USE_TYPE:USE_SET && value)) {
            set_pev(entity, pev_classname, "bot_goal");
            ClassnameChanged(entity);
            server_print("bot_goal enabled!");
        }
    }
    return PLUGIN_CONTINUE;
}

FindByNetname(const netname[]) {
    return engfunc(EngFunc_FindEntityByString, 0, "netname", netname);
}

new flagnames[][][] = {
    {"team two flag", "Red Flag", "Blue Flag", "flag", "Flag 1", "Flag 2", "Flag 3", "Flag 4", ""},
    {"team one flag", "Blue Flag", "Red Flag", "flag", "Flag 1", "Flag 2", "Flag 3", "Flag 4", ""}
};
new dropoffnames[][][] = {
    {"team one dropoff", "Team 1 dropoff", "Red Capture Point", "blue score trigger", "Capture Point 1", "Capture Point 2", "Capture Point 3", "Capture Point 4", ""},
    {"team two dropoff", "Team 2 dropoff", "Blue Capture Point", "red score trigger", "Capture Point 1", "Capture Point 2", "Capture Point 3", "Capture Point 4", ""}
};

bool:GetFlagAndDropoff(iTeam, &flag, &dropoff) {
    for(new iName = 0; flagnames[iTeam][iName][0] && dropoffnames[iTeam][iName][0]; iName++){
        flag = FindByNetname(flagnames[iTeam][iName]);
        if(!flag)
            continue;

        if(!pev(flag, pev_solid) && !pev(flag, pev_movetype))
            continue;

        dropoff = FindByNetname(dropoffnames[iTeam][iName]);
        if(!dropoff)
            continue;
        
        return true;
    }
    flag = 0;
    dropoff = 0;
    return false;
}

GetMoreDistantCenter(iPlayer, entity1, entity2, Float:origin[3]) {
    if(!entity1)
        entity1 = iPlayer;
    if(!entity2)
        entity2 = iPlayer;

    new Float:pc[3];
    new Float:ec[2][3];
    pev(iPlayer, pev_origin, pc);
    GetEntityCenter(entity1, ec[0]);
    GetEntityCenter(entity2, ec[1]);
    new moreDistant = get_distance_f(pc, ec[0]) >= get_distance_f(pc, ec[1]) ? 0 : 1;
    origin[0] = ec[moreDistant][0];
    origin[1] = ec[moreDistant][1];
    origin[2] = ec[moreDistant][2];
}

bool:cz2_find_goal(iPlayer, iTeam, Float:origin[3]) {
    new carryFlag;
    for(new i = 0; i < 3; i++){
        if(!g_czCarryFlags[iTeam][i])
            continue;

        if(pev(g_czCarryFlags[iTeam][i], pev_aiment) == iPlayer)
            carryFlag = g_czCarryFlags[iTeam][i];
    }

    if(!carryFlag) {
        new freeFlag;
        for(new i = 0; i < 3; i++) {
            if(!g_czFreeFlags[iTeam][i])
                continue;

            if(pev(g_czFreeFlags[iTeam][i], pev_solid))
                freeFlag = g_czFreeFlags[iTeam][i];
        }
        
        if(freeFlag) {
            pev(freeFlag, pev_origin, origin);
            return true;
        }
    }

    new Float:playerOrigin[3];
    pev(iPlayer, pev_origin, playerOrigin);
    new Float:minDist;
    new closestCap = 0;
    for(new i = 0; i < 6; i++) {
        if(!g_czCapFlags[iTeam][i])
            continue;

        if(!(pev(g_czCapFlags[iTeam][i], pev_effects) & EF_NODRAW))
            continue;

        new Float:capOrigin[3];
        pev(g_czCapFlags[iTeam][i], pev_origin, capOrigin);
        new Float:dist = get_distance_f(playerOrigin, capOrigin);
        if(!minDist || dist < minDist) {
            minDist = dist;
            closestCap = g_czCapFlags[iTeam][i];
        }
    }

    if(closestCap) {
        pev(closestCap, pev_origin, origin);
        return true;
    }

    return false;
}

bool:tfc_find_goal(iPlayer, Float:origin[3]) {
    new iTeam = pev(iPlayer, pev_team) - 1;
    if(iTeam < 0 || iTeam >= 2)
        return false;

    if(g_cz2)
        return cz2_find_goal(iPlayer, iTeam, origin);

    new flag;
    new dropoff;
    if(GetFlagAndDropoff(iTeam, flag, dropoff)) {
        new holder = pev(flag, pev_aiment);
        if(!holder) {
            //go for the flag
            GetEntityCenter(flag, origin);
            return true;
        }
        if(holder == iPlayer) {
            //go for the capture
            GetEntityCenter(dropoff, origin);
            return true;
        }
        //go for whatever is further
        GetMoreDistantCenter(iPlayer, flag, dropoff, origin);
        return true;
    }

    return false;
}

CountEntities(const classname[]) {
    new count = 0;
    new ent = 0;
    while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", classname))) {
        count++;
    }
    return count;
}

FindRandom(const classnames[][], numClassnames) {
    new count = 0;
    for(new iClassname = 0; iClassname < numClassnames; iClassname++)
        count += CountEntities(classnames[iClassname]);

    new pick = random(count);
    for(new iClassname = 0; iClassname < numClassnames; iClassname++) {
        new ent = 0;
        while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", classnames[iClassname]))) {
            pick--;
            if(pick < 0)
                return ent;
        }
    }
    return 0;
}

bool:FindDistantRandom(iPlayer, Float:origin[3], const classnames[][], numClassnames) {
    // keep the current goal if we are still far away from it
    if(g_player_goals[iPlayer]) {
        new Float:player_origin[3];
        pev(iPlayer, pev_origin, player_origin);
        pev(g_player_goals[iPlayer], pev_origin, origin);
        new Float:dist = get_distance_f(player_origin, origin);
        if(dist > 256)
            return true;
    }

    new random_target = FindRandom(classnames, numClassnames);
    if(!random_target)
        return false;

    GetMoreDistantCenter(iPlayer, g_player_goals[iPlayer], random_target, origin);
    return true;
}

GetVip() {
    for(new i = 1; i <= get_maxplayers(); i++) {
        if(!is_user_alive(i) || GetEntityOwner(i) == g_cstrike)
            continue;
        
        if(GetPDataInt8(i, g_CBasePlayer_m_bIsVIP, g_cstrike))
            return i;
    }
    return 0;
}

const MAX_HOSTAGES = 8;
new g_hostages[MAX_HOSTAGES];
new g_hostage_escorts[MAX_HOSTAGES];
new g_num_hostages;
FindHostages(){
    g_num_hostages = 0;
    new classnames[][] = {"hostage_entity", "monster_scientist"};
    for(new iClassname = 0; iClassname < sizeof(classnames); iClassname++) {
        new ent = 0;
        while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", classnames[iClassname]))) {
            if(!pev(ent, pev_solid) || g_num_hostages >= MAX_HOSTAGES)
                continue;
            
            g_hostages[g_num_hostages] = ent;
            g_hostage_escorts[g_num_hostages] = GetEntityIndex(GetPDataInt32(ent, g_CHostage_m_hTargetEnt, g_cstrike));
            g_num_hostages++;
        }
    }
}

new g_ct_alive;
bool:cstrike_find_goal(iPlayer, Float:origin[3]) {
    new team = pev(iPlayer, pev_team);
    if(g_as_map) {
        new as_classnames[][] = {"func_vip_safetyzone"};
        if(team == 2)
            return FindDistantRandom(iPlayer, origin, as_classnames, sizeof(as_classnames));
            
        new vip = GetVip();
        if(!vip)
            return FindDistantRandom(iPlayer, origin, as_classnames, sizeof(as_classnames));
        
        pev(vip, pev_origin, origin);
        return true;
    }
    if(g_cs_map) {
        if(team == 1) {
            new cs_rescue_classnames[][] = {"func_hostage_rescue", "info_hostage_rescue", "info_player_start"};
            
            new freeHostages = 0;
            new escortingHostages = 0;
            for(new i = 0; i < g_num_hostages; i++){
                if(g_hostage_escorts[i] == 0)
                    freeHostages++;
                if(g_hostage_escorts[i] == iPlayer)
                    escortingHostages++;
            }

            new maxEscortHostages = g_ct_alive ? max(1, g_num_hostages / g_ct_alive) : 1;
            if(freeHostages && escortingHostages < maxEscortHostages) {
                new hostage;
                if(g_player_goals[iPlayer])
                    hostage = pev(g_player_goals[iPlayer], pev_aiment);

                new bool:isHostageFree = false;
                for(new i = 0; i < g_num_hostages; i++)
                    if(g_hostages[i] == hostage && g_hostage_escorts[i] == 0)
                        isHostageFree = true;

                if(!isHostageFree) {
                    new pick = random(freeHostages);
                    for(new i = 0; i < g_num_hostages; i++){
                        if(g_hostage_escorts[i] == 0) {
                            pick--;
                            if(pick < 0) {
                                hostage = g_hostages[i];
                                break;
                            }
                        }
                    }
                }

                if(g_player_goals[iPlayer]) {
                    set_pev(g_player_goals[iPlayer], pev_aiment, hostage);
                    set_pev(g_player_goals[iPlayer], pev_button, IN_USE);
                }

                pev(hostage, pev_origin, origin);
                return true;
            }

            if(g_player_goals[iPlayer])
                set_pev(g_player_goals[iPlayer], pev_aiment, 0);

            return FindDistantRandom(iPlayer, origin, cs_rescue_classnames, sizeof(cs_rescue_classnames));
        }
        if(team == 2) {
            new cs_t_classnames[][] = {"func_hostage_rescue", "info_hostage_rescue", "info_player_start"};
            return FindDistantRandom(iPlayer, origin, cs_t_classnames, sizeof(cs_t_classnames));
        }
    }
    if(g_de_map) {
        if(g_player_goals[iPlayer])
            set_pev(g_player_goals[iPlayer], pev_aiment, 0);
            
        new c4 = engfunc(EngFunc_FindEntityByString, 0, "model", "models/w_c4.mdl");
        if(c4) {
            new Float:player_origin[3];
            pev(iPlayer, pev_origin, player_origin);
            pev(c4, pev_origin, origin);
            if(team == 2)
                return true;

            new Float:dist = get_distance_f(player_origin, origin);
            if(team == 1 && dist <= 1250 && g_player_goals[iPlayer]) {
                set_pev(g_player_goals[iPlayer], pev_aiment, c4);
                set_pev(g_player_goals[iPlayer], pev_button, IN_USE | IN_DUCK);
                return true;
            }
        }
        if(team == 1) {
            new de_ct_classnames[][] = {"func_bomb_target", "info_bomb_target", "info_player_deathmatch"};
            return FindDistantRandom(iPlayer, origin, de_ct_classnames, c4 ? sizeof(de_ct_classnames) - 1 : sizeof(de_ct_classnames));
        }
        if(team == 2) {
            new de_t_classnames[][] = {"func_bomb_target", "info_bomb_target"};
            return FindDistantRandom(iPlayer, origin, de_t_classnames, sizeof(de_t_classnames));
        }
    }
    //fy map
    {
        new fy_classnames[][] = {"info_player_start", "info_player_deathmatch"};
        return FindDistantRandom(iPlayer, origin, fy_classnames, sizeof(fy_classnames));
    }
}


new bool:g_dod_players_have_objects[33];
PlayersHaveObjects() {
    for(new iPlayer = 1; iPlayer <= get_maxplayers(); iPlayer++) {
        g_dod_players_have_objects[iPlayer] = false;
        if(!is_user_connected(iPlayer) || !pev_valid(iPlayer))
            continue;
        
        g_dod_players_have_objects[iPlayer] = GetPDataInt32(iPlayer, g_CBasePlayer_HasObject, g_dod) != 0;
    }
}

dod_find_object(const Float:playerOrigin[3], playerTeam) {
    new Float:minDist = 99999.9;
    new closestObject = 0;

    new ent = 0;
    while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", "dod_object"))) {
        if(pev(ent, pev_effects) & EF_NODRAW)
            continue;

        new m_iTeam = GetPDataInt32(ent, g_CObject_m_iTeam, g_dod);
        if(m_iTeam && 3 - m_iTeam != playerTeam)
            continue;

        new Float:objectOrigin[3];
        pev(ent, pev_origin, objectOrigin);
        new Float:dist = get_distance_f(playerOrigin, objectOrigin);
        if(dist < minDist) {
            minDist = dist;
            closestObject = ent;
        }
    }
    return closestObject;
}

FindDodClosestPoint(player) {
    new Float:playerOrigin[3];
    pev(player, pev_origin, playerOrigin);
    new playerTeam = pev(player, pev_team);
    
    new Float:minDist = 99999.9;
    new closestPoint = 0;

    new ent = 0;
    while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", "dod_control_point"))) {
        new m_iTeam = GetPDataInt32(ent, g_CControlPoint_m_iTeam, g_dod);
        if(m_iTeam == playerTeam)
            continue;

        new myTeamCantTouch = GetPDataInt8(ent, g_CControlPoint_m_bAlliesCantTouch + playerTeam - 1, g_dod); //m_bAxisCantTouch follows
        if(myTeamCantTouch)
            continue;

        new Float:pointOrigin[3];
        pev(ent, pev_origin, pointOrigin);
        new Float:dist = get_distance_f(playerOrigin, pointOrigin);
        if(dist < minDist) {
            minDist = dist;
            closestPoint = ent;
            //server_print("going for closest point %d %f", closestPoint, minDist);
        }
    }
    
    while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", "dod_capture_area"))) {
        new m_nOwningTeam = GetPDataInt32(ent, g_CAreaCapture_m_nOwningTeam, g_dod);
        if(m_nOwningTeam == playerTeam)
            continue;

        new myTeamCanCap = GetPDataInt8(ent, g_CAreaCapture_m_bAlliesCanCap + playerTeam - 1, g_dod); //m_bAxisCanCap follows
        if(!myTeamCanCap)
            continue;

        new areaOrObject = ent;
        new m_bRequiresObject = GetPDataInt8(ent, g_CAreaCapture_m_bRequiresObject, g_dod);
        if(m_bRequiresObject && !g_dod_players_have_objects[player])
            areaOrObject = dod_find_object(playerOrigin, playerTeam);
        if(!areaOrObject)
            continue;
            
        new Float:center[3];
        GetEntityCenter(areaOrObject, center);
        new Float:dist = get_distance_f(playerOrigin, center);
        if(dist < minDist) {
            minDist = dist;
            closestPoint = areaOrObject;
            //server_print("going for closest area %d %f", closestPoint, minDist);
        }
    }

    if(!closestPoint) {
        while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", "func_breakable"))) {
            if(pev(ent, pev_solid) == SOLID_NOT)
                continue;

            new spawnflags = pev(ent, pev_spawnflags);
            if(!(spawnflags & 0x40) || !(spawnflags & (8 << playerTeam)))
                continue;
            
            new breakableOrObject = ent;
            if(!g_dod_players_have_objects[player])
                breakableOrObject = dod_find_object(playerOrigin, playerTeam);
            if(!breakableOrObject)
                continue;

            new Float:center[3];
            GetEntityCenter(breakableOrObject, center);
            new Float:dist = get_distance_f(playerOrigin, center);
            if(dist < minDist) {
                minDist = dist;
                closestPoint = breakableOrObject;
                //server_print("going for closest breakable %d %f", closestPoint, minDist);
            }
        }
    }

    if(!closestPoint && playerTeam > 0 && playerTeam < 3) {
        new enemySpawnClassnames[2][1][32] = {{"info_player_axis"}, {"info_player_allies"}};
        new enemySpawn = FindRandom(enemySpawnClassnames[playerTeam - 1], 1);
        if(enemySpawn) {
            new Float:enemySpawnOrigin[3];
            pev(enemySpawn, pev_origin, enemySpawnOrigin);
            while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", "dod_control_point"))) {
                new m_iTeam = GetPDataInt32(ent, g_CControlPoint_m_iTeam, g_dod);
                if(m_iTeam != playerTeam)
                    continue;

                new Float:pointOrigin[3];
                pev(ent, pev_origin, pointOrigin);
                new Float:dist = get_distance_f(enemySpawnOrigin, pointOrigin);
                if(dist < minDist) {
                    minDist = dist;
                    closestPoint = ent;
                    //server_print("going for closest point to enemy %d %f", closestPoint, minDist);
                }
            }
        }
    }

    return closestPoint;
}

bool:dod_find_goal(iPlayer, Float:origin[3]) {
    new closestPoint = FindDodClosestPoint(iPlayer);
    if(closestPoint) {
        GetEntityCenter(closestPoint, origin);
        return true;
    } else{
        return false;
    }
}

public goal_think() {
    if(g_cs_map) {
        FindHostages();
        g_ct_alive = 0;
        for(new iPlayer = 1; iPlayer <= get_maxplayers(); iPlayer++)
            if(is_user_alive(iPlayer) && pev(iPlayer, pev_team) == 1)
                g_ct_alive++;
    }

    if(g_map_owner == g_dod)
        PlayersHaveObjects();

    for(new iPlayer = 1; iPlayer <= get_maxplayers(); iPlayer++) {
        new bool:should_have_goal = is_user_connected(iPlayer) && ((is_user_bot(iPlayer) && GetEntityOwner(iPlayer) != g_map_owner) || g_goal_watcher[iPlayer]);
        if(!should_have_goal) {
            if(g_player_goals[iPlayer]) {
                fm_remove_entity(g_player_goals[iPlayer]);
                g_player_goals[iPlayer] = 0;
            }
            continue;
        }

        if(g_player_goals[iPlayer])
            set_pev(g_player_goals[iPlayer], pev_button, 0);

        new Float:origin[3];
        new bool:goalFound = false;
        if(g_map_owner == g_cstrike)
            goalFound = cstrike_find_goal(iPlayer, origin);
        if(g_map_owner == g_tfc)
            goalFound = tfc_find_goal(iPlayer, origin);
        if(g_map_owner == g_dod)
            goalFound = dod_find_goal(iPlayer, origin);

        if(goalFound) {
            if(!g_player_goals[iPlayer]) {
                g_player_goals[iPlayer] = CreateGoal();
                set_pev(g_player_goals[iPlayer], pev_owner, iPlayer);
            }
            set_pev(g_player_goals[iPlayer], pev_origin, origin);
        }
        else if(g_player_goals[iPlayer]) {
            fm_remove_entity(g_player_goals[iPlayer]);
            g_player_goals[iPlayer] = 0;
        }
    }
}

public KeyValuePre(entity, kvd) {
    new key[32];
    get_kvd(kvd, KV_KeyName, key, 32);
    if(!equal(key, "classname"))
        return FMRES_IGNORED;

    new value[32];
    get_kvd(kvd, KV_Value, value, 32);
    if(!equal(value, "bot_goal"))
        return FMRES_IGNORED;

    set_kvd(kvd, KV_Value, "info_target");
    set_task(0.0, "HandleBotGoalEntity", entity);
    return FMRES_HANDLED;
}

public HandleBotGoalEntity(entity) {
    set_pev(entity, pev_classname, "bot_goal");
    ClassnameChanged(entity);

    new targetString[64];
    pev(entity, pev_target, targetString, 64);
    //server_print("map bot_goal %d target %s", entity, targetString);
    if(targetString[0]) {
        new target = engfunc(EngFunc_FindEntityByString, 0, "targetname", targetString);
        if(target) {
            set_pev(entity, pev_aiment, entity);
            set_pev(entity, pev_button, pev(entity, pev_button) | IN_USE);
        }
    }

    for(new iGlobalGoal = 0; iGlobalGoal < MAX_GLOBAL_GOALS; iGlobalGoal++) {
        if(g_global_goals[iGlobalGoal])
            continue;
        
        g_global_goals[iGlobalGoal] = entity;
        break;
    }
}

public watch_goal(iPlayer) {
    g_goal_watcher[iPlayer] = !g_goal_watcher[iPlayer];
    if(!g_goal_watcher[iPlayer])
        return PLUGIN_HANDLED;
    
    client_print(iPlayer, print_chat, "You are now tracking the bot goal. Type /goal to stop.");
    return PLUGIN_HANDLED;
}

draw_goal_beam(iReceiver, iFrom, iTo) {
    new classname[32];
    pev(iTo, pev_classname, classname, 32);
    if(!equal(classname, "bot_goal"))
        return;

    message_begin(MSG_ONE_UNRELIABLE, SVC_TEMPENTITY, _, iReceiver);
    write_byte(TE_BEAMENTPOINT);
    write_short(iFrom); // start entity
    new Float:origin[3];
    pev(iTo, pev_origin, origin);
    write_coord(floatround(origin[0]));
    write_coord(floatround(origin[1]));
    write_coord(floatround(origin[2]));
    write_short(g_beam_sprite); // sprite index
    write_byte(1); // framestart
    write_byte(1); // framerate
    write_byte(floatround(g_goal_watch_interval * 10.0)); // life in 0.1's
    write_byte(10); // width
    write_byte(0); // noise
    write_byte(255); // red
    write_byte(0); // green
    write_byte(255); // blue
    write_byte(255); // brightness
    write_byte(0); // speed
    message_end(); 
}

public goal_watch_think() {
    for(new iPlayer = 1; iPlayer <= get_maxplayers(); iPlayer++) {
        if(!g_goal_watcher[iPlayer])
            continue;
        
        if(!is_user_connected(iPlayer)) {
            g_goal_watcher[iPlayer] = false;
            continue;
        }

        new iBot = iPlayer;
        if(pev(iPlayer, pev_iuser1)) {
            iBot = pev(iPlayer, pev_iuser2);
            if(!iBot)
                continue;
        }

        if(g_player_goals[iBot] != 0)
            draw_goal_beam(iPlayer, iBot, g_player_goals[iBot]);
        
        for(new iGlobalGoal = 0; iGlobalGoal < MAX_GLOBAL_GOALS; iGlobalGoal++) {
            if(!g_global_goals[iGlobalGoal])
                break;

            draw_goal_beam(iPlayer, iBot, g_global_goals[iGlobalGoal]);
        }
    }
}

public client_putinserver(iPlayer) {
    g_goal_watcher[iPlayer] = false;
}
