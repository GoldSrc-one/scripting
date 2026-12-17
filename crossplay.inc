#if defined _crossplay_included
    #endinput
#endif
#define _crossplay_included

/**
 * Maximum number of loaded game dlls
 */
const MAX_GAMES = 16;

/**
 * Get total number of loaded game dlls
 *
 * @return			  	 Number of loaded game dlls.
 */
native GetNumGames();

/**
 * If the game has no respective -sgame and is not a map owner, returns false.
 * (If there are no entities from that game, it is inactive.)
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 *
 * @return               true if active.
 */
native bool:IsGameActive(gameIndex);

/**
 * Get game name (gamedir) by index.
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param game			 Output array.
 * @param gameLen		 Output array length.
 * 
 * @return				 Cells written.
 */
native GetGameName(gameIndex, game[], gameLen);

/**
 * Get the gamedir whose crossplay.json config the game uses (a mod without its own entry uses its fallback_dir's, e.g. hldemo -> valve).
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param dir            Output array.
 * @param dirLen         Output array length.
 *
 * @return               Cells written.
 */
native GetGameConfigDir(gameIndex, dir[], dirLen);

/**
 * Get game index by name (gamedir) or -1 if not found or inactive.
 * @param game           Game name (gamedir)
 *
 * @return               Number between 0 and GetNumGames() - 1, or -1 if not found or inactive.
 */
stock GetGameIndex(const game[]) {
    new alias[64];
    copy(alias, 64, game);
    if(equal(game, "cstrike"))
        alias = "czero";
    if(equal(game, "czero"))
        alias = "cstrike";

    new numGames = GetNumGames();
    for(new iGame = 0; iGame < numGames; iGame++) {
        new gameName[64];
        GetGameName(iGame, gameName, 64);
        if(equal(game, gameName) || equal(alias, gameName))
            return IsGameActive(iGame) ? iGame : -1;
    }

    return -1;
}

/**
 * Get game abbreviation by name (gamedir).
 * @param game           Game name (gamedir)
 * @param abbr           Game name abbreviation (out)
 * @param abbrLen        Output array length
 *
 * @return               True if abbreviation has been found.
 */
stock bool:GetGameAbbr(const game[], abbr[], abbrLen) {
    if(equal(game, "cstrike"))  { copy(abbr, abbrLen, "CS");  return true; }
    if(equal(game, "czero"))    { copy(abbr, abbrLen, "CZ");  return true; }
    if(equal(game, "dmc"))      { copy(abbr, abbrLen, "DMC"); return true; }
    if(equal(game, "dod"))      { copy(abbr, abbrLen, "DOD"); return true; }
    if(equal(game, "gearbox"))  { copy(abbr, abbrLen, "OP4"); return true; }
    if(equal(game, "rewolf"))   { copy(abbr, abbrLen, "GC");  return true; }
    if(equal(game, "ricochet")) { copy(abbr, abbrLen, "RC");  return true; }
    if(equal(game, "tfc"))      { copy(abbr, abbrLen, "TFC"); return true; }
    if(equal(game, "valve"))    { copy(abbr, abbrLen, "HL");  return true; }

    copy(abbr, abbrLen, game);
    return false;
}

/**
 * Get index of the game that owns this entity.
 *
 * @param entityIndex    Entity number.
 * 
 * @return				 Game index or -1 if invalid.
 */
native GetEntityOwner(entityIndex);

/**
 * Execute the given callback inside the context of given game.
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param callback       Name of the public function that will be executed in the context.
 * @param ...            Up to 16 cells passed to the callback by value, callback(...).
 * 
 * @return				 Return value of the callback.
 */
native GameContext(gameIndex, const callback[], any:...);

/**
 * Private data (pdata) accessors. Use these instead of fakemeta's get_pdata_* / set_pdata_*:
 * They don't need GameContext and use windows offsets.
 * Floats: Float:GetPDataInt32(...) and SetPDataInt32(..., _:value, ...).
 *
 * @param entityIndex    Entity with private data in that game.
 * @param byteOffset     Offset in bytes.
 * @param gameIndex      Game whose object to use, -1 for the entity's owner.
 */
native GetPDataInt32(entityIndex, byteOffset, gameIndex = -1);
native SetPDataInt32(entityIndex, byteOffset, value, gameIndex = -1);
/** Unsigned byte, e.g. a bool or one of a bool[] */
native GetPDataInt8(entityIndex, byteOffset, gameIndex = -1);
native SetPDataInt8(entityIndex, byteOffset, value, gameIndex = -1);

/**
 * Entity index of a pointer read from pdata; give one of them, the first non-null one is used.
 *
 * @param edict          edict_t*, e.g. an EHANDLE's first cell.
 * @param entvars        entvars_t*, e.g. an object's pev.
 * @param object         CBaseEntity* (or a subclass), an object of objectOwner.
 * @param objectOwner    Game the object belongs to, usually the game whose pdata it was read from.
 * @return               Entity index, 0 if none given or invalid.
 */
native GetEntityIndex(edict = 0, entvars = 0, object = 0, objectOwner = -1);

/**
 * Byte offset of a member from the game's gamedata (crossplay/gamedata/<game>-win.json), for the pdata accessors.
 * Reads the file on each call, so look offsets up once (plugin_init) and keep them.
 *
 * @param gameIndex      Game whose gamedata to use.
 * @param className      Class name, e.g. "CBasePlayer"; its base classes are searched too.
 * @param memberName     Member name, e.g. "m_iTeam".
 * @return               Byte offset, 0 (and an error) if not found.
 */
native GetMemberOffset(gameIndex, const className[], const memberName[]);

/**
 * Is the current map a deathmatch map?
 * 
 * @return				 "true" for deathmatch maps and "false" for teamplay maps.
 */
native bool:IsMapDeathmatch();

/**
 * Respawn the player as if new CS round just started.
 *
 * @param playerIndex	 Number between 1 and 32 inclusive.
 */
native RoundRespawn(playerIndex);

/**
 * Notify CS and DOD about the entity classname.
 * Use this after changing an entity's classname.
 * Otherwise the entity will be invisible to CS/DOD.
 *
 * @param entityIndex	 Index of the entity that had the classname changed.
 */
native ClassnameChanged(entityIndex);

/**
 * Get the name of the game for given client.
 * This is based on the PORT to which the client connected.
 * Use this only if you care about cstrike/czero distinction.
 *
 * @param clientIndex	 Number between 1 and 32 inclusive.
 * @param game			 Output array.
 * @param gameLen		 Output array length.
 *
 * @return				 Cells written.
 */
native GetClientGame(clientIndex, game[], gameLen);

/**
 * Get model index. This is necessary due to the model index mapping.
 * (Each game client receives different model indices to save up on precached models.)
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param model          Name of the model.
 * @param bodyOffset     Returns the body offset in the merged model.
 * @param sequenceOffset Reutrns the sequence offset in the merged model.
 * 
 * @return				 Model index for given name and game.
 */
native GetGameModelIndex(gameIndex, const model[], &bodyOffset = 0, &sequenceOffset = 0);

/**
 * Are all resources used by this entity already precached?
 * Can we spawn this entity without crashing the server?
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param classname      Entity classname in that game.
 *
 * @return               True if every model, sound and event it precaches is already precached,
 *                       false otherwise or for an unknown classname.
 */
native bool:IsPrecached(gameIndex, const classname[]);

/**
 * Adds <game>/models/player/<name>/<name>.mdl as a player model.
 * Call from plugin_precache. Then assign the model name in SetClientModel.
 *
 * @param gameIndex      Number between 0 and GetNumGames() - 1.
 * @param name           Model name, at most 15 characters.
 * @param team           0 = deathmatch maps, 1/2 = teams on team maps (crossplay.json order, e.g. cstrike 1 = CT).
 *
 * @return               False if the model is missing, broken or doesn't fit.
 */
native bool:PrecachePlayerModel(gameIndex, const name[], team = 0);

/**
 * Set DoD GamePlayRules (gameplay_rules_t) bool 
 *
 * @param offset         Byte offset into gameplay_rules_t. 
 * @param value          Bool value to set.
 */
native SetDodGamePlayBool(offset, bool:value);

/**
 * Called right before spawning the player.
 *
 * @param playerIndex	 Number between 1 and 32 inclusive.
 */
forward PrePlayerSpawn(playerIndex);

/**
 * Called right after spawning the player.
 *
 * @param playerIndex	 Number between 1 and 32 inclusive.
 */
forward PostPlayerSpawn(playerIndex);

/**
 * Called by Team Fortress Classic before info_tfgoal gets evaluated.
 */
forward PreDoResults(goalIndex, apIndex, bool:addBonuses);

/**
 * Called by Team Fortress Classic after info_tfgoal gets evaluated.
 */
forward PostDoResults(goalIndex, apIndex, bool:addBonuses);

/**
 * Called by Team Fortress Classic when giving out ammo.
 * Triggered by info_tfgoal or building_dispenser.
 * Return PLUGIN_HANDLED to prevent the original function call.
 * Return PLUGIN_CONTINUE to call the original function.
 *
 * @param playerIndex	 Number between 1 and 32 inclusive.
 * @param shells         "buckshot"
 * @param nails          "9mm"
 * @param rockets	     "rockets"
 * @param cells          "uranium"
 */
forward GiveTFAmmo(playerIndex, shells, nails, rockets, cells);

/**
 * Called when info_target is being Use-d.
 * Useful for custom entities that you want to trigger from a map.
 *
 * @param entity        The info_target entity
 */
forward TargetUse(entity, activator, caller, USE_TYPE:useType, float:value);

/**
 * Called when a player's model is about to change.
 * On team maps, Half-Life-like games pass a team name ("BLUE", "RED") instead of a model.
 * Return PLUGIN_HANDLED after writing another model of the player's game (and team) into model to use it,
 * or "" to reject the model change. PLUGIN_CONTINUE keeps the requested one.
 *
 * @param playerIndex	 Number between 1 and 32 inclusive.
 * @param model          The model being set.
 * @param modelLen       Maximum length of model.
 * @param callerGame     Index of the game dll setting it, -1 outside any game dll.
 */
forward SetClientModel(playerIndex, model[], modelLen, callerGame);

/**
 * Called even when the server is paused.
 */
forward EverySecond();
