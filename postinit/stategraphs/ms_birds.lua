local AddStategraphPostInit = AddStategraphPostInit
local Common = require("ms_birds_common")

local EAT_RANGE = 1.3

local function IsSmallMountainBird(inst)
	return Common.SMALL_BIRDS[inst.prefab] == true
end

AddStategraphPostInit("bird", function(sg)
	-- Eating uses the normal peck animation. The vanilla handler sends EAT to
	-- lunar_eat, which these birds do not have.
	local old_eat = sg.actionhandlers[ACTIONS.EAT]
	sg.actionhandlers[ACTIONS.EAT] = ActionHandler(ACTIONS.EAT, function(inst, action)
		if IsSmallMountainBird(inst) then
			local target = action ~= nil and action.target or nil
			if target ~= nil and target:IsValid() and inst:GetDistanceSqToInst(target) > EAT_RANGE * EAT_RANGE then
				return "ms_approach"
			end
			return "peck"
		end
		if old_eat ~= nil then
			if type(old_eat.deststate) == "function" then
				return old_eat.deststate(inst, action)
			end
			return old_eat.deststate
		end
		return "peck"
	end)

	sg.states.ms_approach = State{
		name = "ms_approach",
		tags = { "moving", "approaching", "canrotate" },

		onenter = function(inst, target)
			local action = inst:GetBufferedAction()
			target = target or (action ~= nil and action.target or nil)
			inst.sg.statemem.target = target
			if target == nil or not target:IsValid() then
				inst.sg:GoToState("idle")
				return
			end
			inst:ForceFacePoint(target.Transform:GetWorldPosition())
			inst.AnimState:PlayAnimation("hop")
			inst.Physics:SetMotorVel(5, 0, 0)
			inst.sg:SetTimeout(6)
		end,

		onupdate = function(inst)
			local target = inst.sg.statemem.target
			if not Common.IsFoodFor(inst, target) then
				inst:ClearBufferedAction()
				inst.sg:GoToState("idle")
				return
			end
			inst:ForceFacePoint(target.Transform:GetWorldPosition())
			if inst:GetDistanceSqToInst(target) <= EAT_RANGE * EAT_RANGE then
				inst.Physics:Stop()
				inst.sg:GoToState("peck")
			end
		end,

		ontimeout = function(inst)
			inst.Physics:Stop()
			inst.sg:GoToState("idle")
		end,

		timeline = {
			TimeEvent(8 * FRAMES, function(inst)
				inst.Physics:Stop()
			end),
		},

		events = {
			EventHandler("animover", function(inst)
				local target = inst.sg.statemem.target
				if Common.IsFoodFor(inst, target) and inst:GetDistanceSqToInst(target) > EAT_RANGE * EAT_RANGE then
					inst.sg:GoToState("ms_approach", target)
				elseif Common.IsFoodFor(inst, target) then
					inst.sg:GoToState("peck")
				else
					inst:ClearBufferedAction()
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			inst.Physics:Stop()
		end,
	}

	local peck = sg.states.peck
	if peck ~= nil then
		local old_timeline = peck.timeline or {}
		local timeline = {}
		for i, event in ipairs(old_timeline) do
			timeline[i] = event
		end
		local function PlayMiningSound(inst)
			if inst.prefab ~= "ms_rockdove" then
				return
			end
			local action = inst:GetBufferedAction()
			if action ~= nil and action.action == ACTIONS.EAT and Common.IsFoodFor(inst, action.target) then
				inst.SoundEmitter:PlaySound("dontstarve/wilson/use_pick_rock")
			end
		end
		table.insert(timeline, FrameEvent(4, PlayMiningSound))
		table.insert(timeline, FrameEvent(12, PlayMiningSound))
		peck.timeline = timeline

		local old_timeout = peck.ontimeout
		peck.ontimeout = function(inst)
			local action = inst:GetBufferedAction()
			local target = action ~= nil and action.target or nil
			if IsSmallMountainBird(inst)
				and action ~= nil and action.action == ACTIONS.EAT
				and target ~= nil and target:IsValid()
				and target.components.edible == nil
				and Common.IsFoodFor(inst, target) then
				if math.random() < 0.3 then
					if inst:GetDistanceSqToInst(target) <= 4 then
						Common.ConsumeOne(target)
					end
					inst:ClearBufferedAction()
					inst.sg:GoToState("idle")
				else
					inst.sg:GoToState("peck")
				end
				return
			end
			if old_timeout ~= nil then
				old_timeout(inst)
			end
		end

		local old_enter = peck.onenter
		peck.onenter = function(inst, ...)
			if IsSmallMountainBird(inst) then
				inst.sg:AddStateTag("pecking")
			end
			if old_enter ~= nil then
				old_enter(inst, ...)
			end
		end
	end
end)
