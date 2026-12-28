require("behaviours/wander")

local Common = require("ms_birds_common")

local FrostcrestBrain = Class(Brain, function(self, inst)
	Brain._ctor(self, inst)
end)

local SEE_FOOD_DIST = 15
local SEE_THREAT_DIST = 7.5
local THREAT_CANT_TAGS = { "notarget", "INLIMBO" }
local THREAT_ONEOF_TAGS = { "player", "monster", "scarytoprey" }

local SEE_SNOWPILE_DIST = 20

local function IsBusy(inst)
	if inst.sg:HasStateTag("ms_foraging") then
		return false
	end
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

-- Nearby creatures make it leave.
local function ShouldLeaveFromThreat(inst)
	if IsBusy(inst) then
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
	if inst.shouldGoAway then
		return nil
	end
	local food = Common.FindFood(inst, SEE_FOOD_DIST)
	if food == nil then
		return nil
	end
	return BufferedAction(inst, food, ACTIONS.EAT)
end

local function ForageSnowpileAction(inst)
	if inst.sg:HasAnyStateTag("busy", "flight", "sleeping") or inst.shouldGoAway then
		return nil
	end
	if inst._ms_forage_time ~= nil and GetTime() < inst._ms_forage_time then
		return nil
	end
	local pile = Common.FindSnowpile(inst, SEE_SNOWPILE_DIST)
	if pile == nil then
		return nil
	end

	local action = BufferedAction(inst, pile, ACTIONS.MS_FROSTCREST_FORAGE)
	local started = GetTime()
	action.validfn = function(act)
		-- Once the berry is found, finish eating it even if the pile changes.
		if inst.sg.currentstate ~= nil and inst.sg.currentstate.name == "ms_frostcrest_eat_found" then
			return true
		end
		if GetTime() - started > 15 then
			return false
		end
		if inst.sg:HasStateTag("ms_foraging") then
			return Common.IsSnowpilePresent(act.target)
		end
		return Common.CanForageSnowpile(inst, act.target)
	end
	action:AddFailAction(function()
		if inst:IsValid() then
			inst._ms_ignored_snowpiles = inst._ms_ignored_snowpiles or setmetatable({}, { __mode = "k" })
			inst._ms_ignored_snowpiles[pile] = GetTime() + 10
			if inst._ms_forage_time == nil or inst._ms_forage_time < GetTime() + 2 then
				inst._ms_forage_time = GetTime() + 2
			end
		end
	end)
	return action
end

local function GetHomePos(inst)
	return inst:GetPosition()
end

function FrostcrestBrain:OnStart()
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
				local inst = self.inst
				local state = inst.sg.currentstate ~= nil and inst.sg.currentstate.name or nil
				return inst.shouldGoAway
					and not inst.components.health:IsDead()
					and state ~= "distress_pre" and state ~= "distress"
					and not inst.sg:HasAnyStateTag("frozen", "stunned", "electrocute", "knockback", "sleeping")
			end, "Go away", DoAction(self.inst, function(inst)
				return BufferedAction(inst, nil, ACTIONS.GOHOME)
			end)),

			WhileNode(function()
				return ShouldLeaveFromThreat(self.inst)
			end, "Avoid threat", DoAction(self.inst, GoAway)),

			WhileNode(function()
				return self.inst.components.hauntable ~= nil and self.inst.components.hauntable.panic
			end, "Panic", DoAction(self.inst, GoAway)),

			DoAction(self.inst, EatFoodAction),
			DoAction(self.inst, ForageSnowpileAction),
			Wander(self.inst, GetHomePos, 5),
		}, 0.5)),
	}, 0.5)

	self.bt = BT(self.inst, root)
end

return FrostcrestBrain
