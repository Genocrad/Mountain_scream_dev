require "behaviours/wander"
require "behaviours/runaway"
require "behaviours/doaction"
require "behaviours/leashatdist"
local BrainCommon = require("brains/braincommon")

local AVOID_PLAYER_DIST = 5
local AVOID_PLAYER_STOP = 6

local SEE_BAIT_DIST = 5
local FINDFOOD_CANT_TAGS = { "INLIMBO", "outofreach" }

local WANDER_TIMING = {minwaittime = 10, randwaittime = 10}

local MS_CRYSTAL_SCHOKERBRAIN = Class(Brain, function(self, inst)
    Brain._ctor(self, inst)
end)

local function TimerHack(inst)
  if inst.components.combat.target then
    return inst.components.combat.target
  end
end

local function GetTargetPos(inst)
	local target = inst.components.combat.target
	return target and target:GetPosition() or nil
end

function MS_CRYSTAL_SCHOKERBRAIN:OnStart()
    local root = PriorityNode(
    {
      BrainCommon.PanicTrigger(self.inst),
      BrainCommon.ElectricFencePanicTrigger(self.inst),
      IfNode(function() return self.inst.sg:HasStateTag("shock_charge") end, "Start connection",
        ActionNode(function() --[[do nothing]] end)
      ),
      IfNode(function() return math.random() > 0.5 end, "Start connection",
        RunAway(self.inst, "allytoavoid", 5, 7, nil, nil, nil, true)
      ),
      LeashAtDist(self.inst, TimerHack, AVOID_PLAYER_DIST, AVOID_PLAYER_STOP, 20, true),
        --RunAway(self.inst, "scarytoprey", AVOID_PLAYER_DIST, AVOID_PLAYER_STOP, TimerHack, nil, nil, true),
        
        --DoAction(self.inst, EatFoodAction),
        Wander(self.inst),
    }, .25)
    self.bt = BT(self.inst, root)
end

return MS_CRYSTAL_SCHOKERBRAIN
