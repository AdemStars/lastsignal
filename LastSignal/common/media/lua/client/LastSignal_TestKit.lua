-- Last Signal : PROVISOIRE, pour les tests.
-- À chaque nouvelle partie, le personnage commence avec un Nokia 2110 et un chargeur.
-- On supprimera ce fichier quand les téléphones apparaîtront dans le monde.
require "LastSignal_Config"

local function giveTestKit(player)
    player:getInventory():AddItem(LastSignal.PHONE_TYPE)
    player:getInventory():AddItem(LastSignal.CHARGER_TYPE)
end

Events.OnNewGame.Add(giveTestKit)
