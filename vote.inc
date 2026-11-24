/**
 * Yes/no vote shared by the menu plugins.
 * vote_menu(player, title, action) shows the vote to every human; if it passes, the public function
 * named action runs (g_votePlayerId is who started it, g_voteValue is free for the caller to use).
 */

const g_vote_menu_task = 100;
const g_vote_action_task = 200;

stock bool:FALSE = false;
#define ANNOUNCE(%0,%1,%2) \
do { \
    new player_name[64];\
    get_user_name(%0, player_name, 64);\
    log_message(%1, player_name, %2);\
    client_print(0, print_chat, %1, player_name, %2);\
} while(FALSE)

new g_voting = false;
new g_voters = 0;
new g_voteYes = 0;
new g_voteNo = 0;
new g_voteMenu = 0;
new g_voteAction[32];
new g_votePlayerId = 0;
new g_voteValue = 0;

const maxBans = 32;
new g_voteBanIDs[maxBans];
new Float:g_voteBanTimes[maxBans];

public vote_menu(player_id, menuTitle[], action[32]) {
    if(g_voting) {
        client_print(player_id, print_chat, "Cannot vote right now!");
        return;
    }

    new userid =  get_user_userid(player_id);
    new Float:time = get_gametime();
    for(new i = 0; i < maxBans; i++) {
        if(g_voteBanTimes[i] < time)
            break;

        if(g_voteBanIDs[i] == userid) {
            client_print(player_id, print_chat, "You cannot vote in next %.0f seconds!", g_voteBanTimes[i] - time);
            return;
        }
    }

    new menu = menu_create(menuTitle, "vote_menu_handler");
    menu_additem(menu, "Yes do it!");
    menu_additem(menu, "No don't do it!");

    g_voting = true;
    g_voters = 0;
    g_voteNo = 0;
    g_voteYes = 0;
    g_voteMenu = menu;
    g_voteAction = action;
    g_votePlayerId = player_id;

    for(new i = 1; i <= get_maxplayers(); i++) {
        // the starter always counts (a bot starter would leave the vote open forever)
        if(i != player_id && (!is_user_connected(i) || is_user_bot(i) || is_user_hltv(i)))
            continue;

        if(i != player_id) {
            menu_display(i, menu);
            set_task(10.0, "vote_menu_cancel", g_vote_menu_task + i);
        }

        g_voters++;
    }

    if(g_voters > 1) {
        client_print(player_id, print_chat, "You have started a vote.");
    }

    vote_menu_handler(player_id, menu, 0);
}

public vote_menu_handler(player_id, menu, item) {
    remove_task(g_vote_menu_task + player_id);

    if(item == 0) {
        g_voteYes++;
    }
    if(item == 1) {
        g_voteNo++;
    }
    g_voters--;

    if(g_voters != 0)
        return PLUGIN_HANDLED;

    g_voting = false;
    menu_destroy(menu);

    if(g_voteYes <= g_voteNo) {
        client_print(g_votePlayerId, print_chat, "The vote failed, you will not be able to vote again for the next 5 minutes.");
        for(new i = maxBans - 1; i > 0; i--) {
            g_voteBanIDs[i] = g_voteBanIDs[i - 1];
            g_voteBanTimes[i] = g_voteBanTimes[i - 1];
        }
        g_voteBanIDs[0] = get_user_userid(g_votePlayerId);
        g_voteBanTimes[0] = get_gametime() + 300.0;
        return PLUGIN_HANDLED;
    }

    set_task(0.0, g_voteAction, g_vote_action_task);
    return PLUGIN_HANDLED;
}

public vote_menu_cancel(task_id) {
    show_menu(task_id - g_vote_menu_task, 0, "^n", 1 );
    vote_menu_handler(task_id - g_vote_menu_task, g_voteMenu, MENU_EXIT);
}
