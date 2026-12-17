#include <amxmodx>
#include <amxmisc>
#include "crossplay"

const AUTH_LEN = 35;
const GAME_LEN = 32;
const MODEL_LEN = 16;

new Trie:g_assigned;
new Trie:g_models;
new g_path[128];

public plugin_precache() {
    g_assigned = TrieCreate();
    g_models = TrieCreate();
    get_datadir(g_path, charsmax(g_path));
    add(g_path, charsmax(g_path), "/playermodels.txt");

    new f = fopen(g_path, "rt");
    if(!f)
        return;

    new line[128], auth[AUTH_LEN], game[GAME_LEN], model[MODEL_LEN], time[16];
    while(fgets(f, line, charsmax(line))) {
        if(!ParseLine(line, auth, game, model, time))
            continue;

        new iGame = FindGame(game);
        TrieSetCell(g_models, model, iGame);
        if(iGame != -1 && IsGameActive(iGame) && PrecachePlayerModel(iGame, model))
            TrieSetString(g_assigned, auth, model);
    }
    fclose(f);
}

public plugin_init() {
    register_plugin("PlayerModels", __DATE__, "GoldSrc.one");
}

public SetClientModel(playerIndex, model[], modelLen, callerGame) {
    new iGame = GetEntityOwner(playerIndex);
    if(iGame == -1)
        return PLUGIN_CONTINUE;

    new auth[AUTH_LEN], assigned[MODEL_LEN], assignedGame;
    get_user_authid(playerIndex, auth, charsmax(auth));
    if(TrieGetString(g_assigned, auth, assigned, charsmax(assigned))
        && TrieGetCell(g_models, assigned, assignedGame) && assignedGame == iGame) {
        copy(model, modelLen, assigned);
        return PLUGIN_HANDLED;
    }

    if(TrieKeyExists(g_models, model)) {
        model[0] = 0;
        return PLUGIN_HANDLED;
    }

    return PLUGIN_CONTINUE;
}

public client_authorized(id, const authid[]) {
    new auth[AUTH_LEN];
    get_user_authid(id, auth, charsmax(auth));
    if(!TouchLine(auth))
        return;

    new assigned[MODEL_LEN];
    if(is_user_connected(id) && TrieGetString(g_assigned, auth, assigned, charsmax(assigned)))
        set_user_info(id, "model", assigned);
}

FindGame(const name[]) {
    new game[GAME_LEN];
    for(new i = 0; i < GetNumGames(); i++) {
        GetGameName(i, game, charsmax(game));
        if(equal(game, name))
            return i;
    }
    return -1;
}

TouchLine(const auth[]) {
    new f = fopen(g_path, "rt");
    if(!f)
        return false;

    new tmpPath[140];
    formatex(tmpPath, charsmax(tmpPath), "%s.tmp", g_path);
    new tmp = fopen(tmpPath, "wt");
    if(!tmp) {
        fclose(f);
        return false;
    }

    new found = false;
    new line[128], lineAuth[AUTH_LEN], game[GAME_LEN], model[MODEL_LEN], time[16];
    while(fgets(f, line, charsmax(line))) {
        if(!ParseLine(line, lineAuth, game, model, time))
            continue;
        if(equal(lineAuth, auth)) {
            found = true;
            num_to_str(get_systime(), time, charsmax(time));
        }
        fprintf(tmp, "%s^t%s^t%s^t%s^n", lineAuth, game, model, time);
    }
    fclose(f);
    fclose(tmp);

    if(!found) {
        delete_file(tmpPath);
        return false;
    }
    
    if(!rename_file(tmpPath, g_path, 1)) {
        delete_file(g_path);
        rename_file(tmpPath, g_path, 1);
    }
    return true;
}

// authid <tab> game <tab> model <tab> time
ParseLine(line[], auth[AUTH_LEN], game[GAME_LEN], model[MODEL_LEN], time[16]) {
    trim(line);
    new pos = 0;
    return NextField(line, pos, auth, charsmax(auth)) && NextField(line, pos, game, charsmax(game))
        && NextField(line, pos, model, charsmax(model)) && NextField(line, pos, time, charsmax(time));
}

NextField(const line[], &pos, out[], outLen) {
    new len = 0;
    while(line[pos] && line[pos] != '^t') {
        if(len < outLen)
            out[len++] = line[pos];
        pos++;
    }
    out[len] = 0;
    if(line[pos] == '^t')
        pos++;
    return len > 0;
}
