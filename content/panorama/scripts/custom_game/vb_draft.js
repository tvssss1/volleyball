(function () {
    "use strict";

    var context = $.GetContextPanel();
    var selection = DOTA_GameState.DOTA_GAMERULES_STATE_HERO_SELECTION;
    var strategy = DOTA_GameState.DOTA_GAMERULES_STATE_STRATEGY_TIME;
    var layer = $("#VBPicker");
    var roster = $("#VBRoster");
    var pregame, header, headerVisibility;
    var roles = {};
    var limits = { CORE: 3, SUPPORT: 2 };
    var cards = {};
    var hidden = [];

    function restore() {
        hidden.forEach(function (item) {
            if (item.panel.IsValid()) item.panel.style.visibility = item.visibility;
        });
        hidden = [];
    }

    function detach() {
        restore();
        if (header && header.IsValid()) header.style.visibility = headerVisibility;
        layer.visible = false;
        layer.SetParent(context);
        pregame = null;
    }

    function bindCard(button, role) {
        var name = button.id;
        roles[name] = role;
        button.style.backgroundImage = 'url("file://{images}/heroes/selection/' + name + '.png")';
        button.SetPanelEvent("onactivate", function () {
            if (button.enabled && Game.GameStateIs(selection)) {
                GameEvents.SendCustomGameEventToServer("vb_select_hero", { hero: name });
            }
        });
        cards[name] = button;
    }

    function attach() {
        var root = context;
        while (root.GetParent()) root = root.GetParent();
        var players = root.FindChildTraverse("RadiantTeamPlayers");
        header = players && players.GetParent();
        if (!header || header.id !== "Header" || !header.FindChildTraverse("DireTeamPlayers")) return;
        var parent = header.GetParent();
        var main = parent.FindChildTraverse("MainContents");
        if (!main || parent.FindChild("VBPicker")) return;

        // Insert below both native screens and the header. Never reparent the player slots.
        layer.SetParent(parent);
        parent.MoveChildBefore(layer, main);
        pregame = parent;
        // Dota collapses its own header when a HeroSelection overlay is registered.
        headerVisibility = header.style.visibility;
        header.style.visibility = "visible";
        roster.visible = false;
        layer.visible = true;
    }

    function updateCards() {
        var local = Game.GetLocalPlayerInfo();
        var team = local && local.player_team_id;
        var taken = {};
        var counts = { CORE: 0, SUPPORT: 0 };
        var playable = team === 2 || team === 3;
        if (playable) {
            Game.GetPlayerIDsOnTeam(team).forEach(function (id) {
                var info = Game.GetPlayerInfo(id);
                var hero = info && info.player_selected_hero;
                var role = roles[hero];
                if (role) {
                    taken[hero] = true;
                    counts[role]++;
                }
            });
        }
        var locked = local && roles[local.player_selected_hero] && local.player_selected_hero;
        Object.keys(cards).forEach(function (name) {
            var role = roles[name];
            var unavailable = taken[name] || counts[role] >= limits[role];
            var button = cards[name];
            button.enabled = playable && !locked && !unavailable;
            button.SetHasClass("Unavailable", unavailable && locked !== name);
            button.SetHasClass("Selected", locked === name);
        });
    }

    function refresh() {
        var state = Game.GetState();
        if (state !== selection && state !== strategy) {
            if (pregame) detach();
            if (state < DOTA_GameState.DOTA_GAMERULES_STATE_PRE_GAME) $.Schedule(0.1, refresh);
            return;
        }
        if (!pregame) attach();
        if (pregame) {
            // A locked player can open strategy while other players are still picking.
            var picking = state === selection && !pregame.BHasClass("StrategyVisible");
            roster.visible = picking;
            if (picking && !hidden.length) {
                ["MainContents", "BottomPanelsContainer"].forEach(function (id) {
                    var panel = pregame.FindChild(id);
                    if (!panel) return;
                    hidden.push({ panel: panel, visibility: panel.style.visibility });
                    panel.style.visibility = "collapse";
                });
            } else if (!picking && hidden.length) {
                restore();
            }
            if (picking) updateCards();
        }
        $.Schedule(0.1, refresh);
    }

    $("#VBCores").Children().forEach(function (button) { bindCard(button, "CORE"); });
    $("#VBSupports").Children().forEach(function (button) { bindCard(button, "SUPPORT"); });
    $.Schedule(0, refresh);
})();
