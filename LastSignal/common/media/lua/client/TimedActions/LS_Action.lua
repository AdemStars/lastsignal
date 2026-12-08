-- Last Signal : une "action longue" générique (barre de progression au-dessus du personnage).
-- Exemple : LastSignal.doAction(player, 300, "Craft", function(p) ... end)
-- 300 = durée (environ 50 = une seconde à vitesse normale).
require "TimedActions/ISBaseTimedAction"
require "TimedActions/ISTimedActionQueue"

LS_Action = ISBaseTimedAction:derive("LS_Action")

function LS_Action:new(character, duration, anim, onDone)
    local o = ISBaseTimedAction.new(self, character)
    o.duration = duration
    o.maxTime = duration
    o.anim = anim
    o.onDone = onDone
    o.stopOnWalk = true
    o.stopOnRun = true
    return o
end

function LS_Action:getDuration()
    return self.duration or 100
end

function LS_Action:isValid()
    return true
end

function LS_Action:start()
    if self.anim then pcall(function() self:setActionAnim(self.anim) end) end
end

function LS_Action:update()
end

function LS_Action:stop()
    ISBaseTimedAction.stop(self)
end

-- Fin de l'action : on lance l'effet une seule fois.
function LS_Action:perform()
    if not self.done then
        self.done = true
        self.onDone(self.character)
    end
    ISBaseTimedAction.perform(self)
end

-- Build 42 : certaines versions appellent aussi complete(). L'effet est déjà fait dans perform().
function LS_Action:complete()
    return true
end

LastSignal = LastSignal or {}
function LastSignal.doAction(player, duration, anim, onDone)
    ISTimedActionQueue.add(LS_Action:new(player, duration, anim, onDone))
end
