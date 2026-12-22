local Common = require("ms_birds_common")

local BirdBrain = Class(Brain, function(self, inst)
	Brain._ctor(self, inst)
end)

local FLYAWAY_CANT_TAGS = { "notarget", "INLIMBO" }
local FLYAWAY_ONEOF_TAGS = { "player", "monster", "scarytoprey" }

local SEEK_RANGE = 12
local EAT_RANGE = 1.3

local function ShouldFlyAway(inst)
	if inst.sg:HasAnyStateTag("sleeping", "busy", "flight") then
		return false
	end
	if Common.IsCaveNight() or TheWorld.state.islunarhailing then
		return true
	end
	if inst.components.health ~= nil and inst.components.health.takingfiredamage
		and not (inst.components.burnable ~= nil and inst.components.burnable:IsBurning()) then
		return true
	end
	return FindEntity(inst, inst.flyawaydistance or TUNING.BIRD_SEE_THREAT_DISTANCE, nil, nil, FLYAWAY_CANT_TAGS, FLYAWAY_ONEOF_TAGS) ~= nil
end

local function FlyAway(inst)
	inst:PushEvent("flyaway")
end

local function GetFoodTarget(inst)
	if not inst._ms_seeks_food then
		local action = inst:GetBufferedAction()
		if action ~= nil and action.action == ACTIONS.EAT and Common.IsFoodFor(inst, action.target) then
			return action.target
		end
		return nil
	end

	local action = inst:GetBufferedAction()
	if action ~= nil and action.action == ACTIONS.EAT and Common.IsFoodFor(inst, action.target) then
		return action.target
	end
	return Common.FindFood(inst, SEEK_RANGE)
end

local function WantsFood(inst)
	if inst.sg:HasAnyStateTag("sleeping", "busy", "flight") then
		return false
	end
	if inst.components.inventoryitem ~= nil and inst.components.inventoryitem:IsHeld() then
		return false
	end
	return GetFoodTarget(inst) ~= nil
end

local function PursueFood(inst)
	if inst.sg:HasAnyStateTag("sleeping", "busy", "flight", "pecking", "approaching") then
		return
	end
	local food = GetFoodTarget(inst)
	if food == nil then
		return
	end

	local action = inst:GetBufferedAction()
	if action == nil or action.action ~= ACTIONS.EAT or action.target ~= food then
		inst:ClearBufferedAction()
		inst:PushBufferedAction(BufferedAction(inst, food, ACTIONS.EAT))
	end

	if inst:GetDistanceSqToInst(food) > EAT_RANGE * EAT_RANGE then
		inst.sg:GoToState("ms_approach", food)
	else
		inst:FacePoint(food.Transform:GetWorldPosition())
		inst.sg:GoToState("peck")
	end
end

function BirdBrain:OnStart()
	local fly_away_fn = function()
		FlyAway(self.inst)
	end

	local root = PriorityNode({
		WhileNode(function()
			return self.inst.components.hauntable ~= nil and self.inst.components.hauntable.panic
		end, "PanicHaunted", ActionNode(fly_away_fn)),

		IfNode(function()
			return ShouldFlyAway(self.inst)
		end, "Threat Near", ActionNode(fly_away_fn)),

		EventNode(self.inst, "threatnear", ActionNode(fly_away_fn)),
		EventNode(self.inst, "gohome", ActionNode(fly_away_fn)),

		WhileNode(function()
			return WantsFood(self.inst)
		end, "Find Food", ActionNode(function()
			PursueFood(self.inst)
		end)),
	}, 0.25)

	self.bt = BT(self.inst, root)
end

return BirdBrain
