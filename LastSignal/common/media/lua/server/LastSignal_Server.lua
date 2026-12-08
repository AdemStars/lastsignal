-- Last Signal : la partie serveur (multijoueur).
-- Le serveur fait passer les SMS d'un joueur à l'autre.
-- En solo, ce fichier ne sert pas : les SMS restent sur le personnage.
require "LastSignal_Config"

local function findPlayer(username)
    local players = getOnlinePlayers()
    if not players then return nil end
    for i = 0, players:size() - 1 do
        local p = players:get(i)
        if p:getUsername() == username then return p end
    end
    return nil
end

local function onClientCommand(module, command, player, args)
    if module ~= "LastSignal" then return end
    if command == "sms" then
        if not LastSignal.isNetworkUp() then return end
        local target = findPlayer(args.to)
        if target then
            sendServerCommand(target, "LastSignal", "sms", { from = player:getUsername(), text = args.text })
        else
            sendServerCommand(player, "LastSignal", "smsFail", { to = args.to })
        end
    end
end

Events.OnClientCommand.Add(onClientCommand)
