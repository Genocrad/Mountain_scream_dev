require("behaviours/standandattack")
require("behaviours/wander")

local Common = require("ms_birds_common")

local FrostcrestBrain = Class(Brain, function(self, inst)
	Brain._ctor(self, inst)
end)

local SEE_FOOD_DIST = 15
local SEE_THREAT_DIST = 7.5
local THREAT_CANT_TAGS = { "notarget", "INLIMBO" }
local THREAT_ONEOF_TAGS = { "player", "monster", "scarytoprey" }

local function IsBusy(inst)
	return inst.sg:HasAnyStateTag("sleeping", "busy", "flight")
end

local function IsThreat(guy)
	return not guy:HasTag("ms_frostcrest")
end

local function FindThreat(inst)
	return FindEntity(inst, SEE_THREAT_DIST, IsThreat, nil, THREAT_CANT_TAGS, THREAT_ONEOF_TAGS)
end

local function ShouldLeaveForNight(inst)
	return not IsBusy(inst) and (Common.IsCaveNight() or TheWorld.state.islunarhailing)
end

local function ShouldLeaveFromFire(inst)
	return not IsBusy(inst)
		and inst.components.health ~= nil
		and inst.components.health.takingfiredamage
		and not (inst.components.burnable ~= nil and inst.components.burnable:IsBurning())
end

-- Nearby creatures make it leave. It only fights back after being attacked,
-- which is handled by the attacked event setting its combat target.
local function ShouldLeaveFromThreat(inst)
	if IsBusy(inst) then
		return false
	end
	if inst.components.combat ~= nil and inst.components.combat:HasTarget() then
		return false
	end
	return FindThreat(inst) ~= nil
end

local function GoAway(inst)
	inst.shouldGoAway = true
	return BufferedAction(inst, nil, ACTIONS.GOHOME)
end

local function EatFoodAction(inst)
	if inst.sg:HasStateTag("busy") or inst.sg:HasStateTag("flight") then
		return nil
	end
	if inst.components.combat ~= nil and inst.components.combat:HasTarget() then
		return nil
	end
	local food = Common.FindFood(inst, SEE_FOOD_DIST)
	if food == nil then
		return nil
	end
	return BufferedAction(inst, food, ACTIONS.EAT)
end

local function GetHomePos(inst)
	return inst:GetPosition()
end

local function KeepRetaliationTarget(inst, target)
	return target ~= nil
		and target:IsValid()
		and inst.components.combat:CanTarget(target)
		and inst:IsNear(target, 10)
end

function FrostcrestBrain:OnStart()
	self.inst.components.combat:SetKeepTargetFunction(KeepRetaliationTarget)

	local root = PriorityNode({
		WhileNode(function()
			return not self.inst.sg:HasAnyStateTag("flight")
		end, "On the ground", PriorityNode({
			WhileNode(function()
				return ShouldLeaveFromFire(self.inst)
			end, "Leave fire", DoAction(self.inst, GoAway)),

			WhileNode(function()
				return ShouldLeaveForNight(self.inst)
			end, "Leave at night", DoAction(self.inst, GoAway)),

			WhileNode(function()
				return self.inst.shouldGoAway
			end, "Go away", DoAction(self.inst, function(inst)
				return BufferedAction(inst, nil, ACTIONS.GOHOME)
			end)),

			StandAndAttack(self.inst),

			WhileNode(function()
				return ShouldLeaveFromThreat(self.inst)
			end, "Avoid threat", DoAction(self.inst, GoAway)),

			WhileNode(function()
				return self.inst.components.hauntable ~= nil and self.inst.components.hauntable.panic
			end, "Panic", DoAction(self.inst, GoAway)),

			DoAction(self.inst, EatFoodAction),
			Wander(self.inst, GetHomePos, 5),
		}, 0.5)),
	}, 0.5)

	self.bt = BT(self.inst, root)
end

return FrostcrestBrain
