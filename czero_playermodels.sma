#include <amxmodx>

#include "crossplay"

public plugin_init() {
    register_plugin("CZero PlayerModels", __DATE__, "GoldSrc.one");
}

public SetClientModel(playerIndex, model[], modelLen, callerGame) {
    if(callerGame < 0)
        return PLUGIN_CONTINUE;

    new game[64];
    GetClientGame(playerIndex, game, 64);
    if(!equal(game, "czero"))
        return PLUGIN_CONTINUE;

    if(equal(model, "terror") || equal(model, "leet") || equal(model, "arctic") || equal(model, "guerilla")) {
        copy(model, modelLen, "militia");
        return PLUGIN_HANDLED;
    }

    if(equal(model, "urban") || equal(model, "gsg9") || equal(model, "gign") || equal(model, "sas")) {
        copy(model, modelLen, "spetsnaz");
        return PLUGIN_HANDLED;
    }

    return PLUGIN_CONTINUE;
}
