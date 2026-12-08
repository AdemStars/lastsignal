-- Last Signal - étape 1
-- Ce fichier sert seulement à vérifier que le mod est bien chargé.
-- Quand la partie démarre, on écrit une ligne dans la console du jeu
-- et on affiche un petit texte au-dessus de la tête du personnage.

local function onGameStart()
    print("[LastSignal] Le mod est bien charg\195\169 !")
    local player = getPlayer()
    if player then
        player:Say("Last Signal est charg\195\169.")
    end
end

Events.OnGameStart.Add(onGameStart)
