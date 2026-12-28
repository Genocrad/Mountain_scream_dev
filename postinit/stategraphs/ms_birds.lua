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

------------------------------------------------------------------------------------------------------------------------
-- Frostcrest: peck snow piles to find berries.

AddStategraphPostInit("buzzard", function(sg)
	local function FinishAction(inst, action, success)
		if action ~= nil then
			if inst.bufferedaction == action then
				inst.bufferedaction = nil
			end
			if success then
				action:Succeed()
			else
				action:Fail()
			end
		end
	end

	local function ReleasePile(inst, pile)
		if pile ~= nil and pile._ms_forager == inst then
			pile._ms_forager = nil
		end
	end

	local function OnForageExit(inst, nextstate)
		local mem = inst.sg.statemem
		if nextstate == "ms_frostcrest_forage2" or nextstate == "ms_frostcrest_eat_found" then
			return
		end
		ReleasePile(inst, mem.pile)
		if mem.action ~= nil and inst.bufferedaction == mem.action then
			FinishAction(inst, mem.action, false)
		end
	end

	local function EnterForage(inst, data)
		local action = data ~= nil and data.action or inst.bufferedaction
		local pile = action ~= nil and action.target or nil
		inst.sg.statemem.action = action
		inst.sg.statemem.pile = pile

		if action == nil or pile == nil or not Common.CanForageSnowpile(inst, pile)
			or not Common.IsNearSnowpile(inst, pile) then
			inst.sg:GoToState("idle")
			return
		end

		pile._ms_forager = inst
		inst.components.locomotor:Stop()
		inst.Physics:Stop()
		inst:ForceFacePoint(pile.Transform:GetWorldPosition())
		inst.AnimState:PlayAnimation("atk")
		inst.sg:SetTimeout(3)
	end

	local function CheckForage(inst)
		local mem = inst.sg.statemem
		if mem.action == nil or inst.bufferedaction ~= mem.action
			or not Common.IsSnowpilePresent(mem.pile) then
			inst.sg:GoToState("idle")
			return false
		end
		return true
	end

	local function PlayPeckSound(inst)
		inst.SoundEmitter:PlaySound(inst.sounds.attack)
	end

	sg.states.ms_frostcrest_forage = State{
		name = "ms_frostcrest_forage",
		tags = { "busy", "caninterrupt", "ms_foraging" },

		onenter = EnterForage,
		onupdate = CheckForage,
		ontimeout = function(inst)
			inst.sg:GoToState("idle")
		end,

		timeline = {
			FrameEvent(13, PlayPeckSound),
		},

		events = {
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() and CheckForage(inst) then
					inst.sg:GoToState("ms_frostcrest_forage2", { action = inst.sg.statemem.action })
				end
			end),
		},

		onexit = OnForageExit,
	}

	sg.states.ms_frostcrest_forage2 = State{
		name = "ms_frostcrest_forage2",
		tags = { "busy", "caninterrupt", "ms_foraging" },

		onenter = EnterForage,
		onupdate = CheckForage,
		ontimeout = function(inst)
			inst.sg:GoToState("idle")
		end,

		timeline = {
			FrameEvent(13, function(inst)
				PlayPeckSound(inst)
				if not CheckForage(inst) then
					return
				end
				local pile = inst.sg.statemem.pile
				local berry = SpawnPrefab(math.random() < 0.2 and "berries_juicy" or "berries")
				if berry ~= nil then
					local x, y, z = inst.Transform:GetWorldPosition()
					local px, _, pz = pile.Transform:GetWorldPosition()
					local dx, dz = px - x, pz - z
					local dist = math.sqrt(dx * dx + dz * dz)
					if dist > 0 then
						local offset = math.min(0.3, dist)
						x = x + dx / dist * offset
						z = z + dz / dist * offset
					end
					berry.Transform:SetPosition(x, 0, z)
					inst.sg.statemem.berry = berry
					pile._ms_forage_cooldown = GetTime() + 120
					inst._ms_forage_time = GetTime() + 15 + math.random() * 10
				end
			end),
		},

		events = {
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					local mem = inst.sg.statemem
					if mem.berry ~= nil and Common.IsFoodFor(inst, mem.berry)
						and inst.bufferedaction == mem.action then
						inst.sg:GoToState("ms_frostcrest_eat_found", {
							action = mem.action,
							pile = mem.pile,
							berry = mem.berry,
						})
					else
						FinishAction(inst, mem.action, mem.berry ~= nil)
						inst.sg:GoToState("idle")
					end
				end
			end),
		},

		onexit = OnForageExit,
	}

	sg.states.ms_frostcrest_eat_found = State{
		name = "ms_frostcrest_eat_found",
		tags = { "busy", "caninterrupt", "ms_foraging" },

		onenter = function(inst, data)
			inst.sg.statemem.action = data.action
			inst.sg.statemem.pile = data.pile
			inst.sg.statemem.berry = data.berry
			inst.components.locomotor:Stop()
			inst.Physics:Stop()
			inst:ForceFacePoint(data.berry.Transform:GetWorldPosition())
			inst.AnimState:PlayAnimation("peck")
			inst.sg:SetTimeout(3)
		end,

		ontimeout = function(inst)
			inst.sg:GoToState("idle")
		end,

		events = {
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					local mem = inst.sg.statemem
					local berry = mem.berry
					local success = false
					if Common.IsFoodFor(inst, berry) and inst:GetDistanceSqToInst(berry) <= 4 then
						success = inst.components.eater:Eat(berry) == true
					end
					FinishAction(inst, mem.action, success)
					inst.sg:GoToState("idle")
					if inst.brain ~= nil then
						inst.brain:ForceUpdate()
					end
				end
			end),
		},

		onexit = OnForageExit,
	}

	sg.actionhandlers[ACTIONS.MS_FROSTCREST_FORAGE] = ActionHandler(ACTIONS.MS_FROSTCREST_FORAGE, function(inst, action)
		if inst.prefab == "ms_frostcrest"
			and not inst.components.health:IsDead()
			and not inst.shouldGoAway
			and not inst.sg:HasAnyStateTag("busy", "flight", "sleeping")
			and Common.CanForageSnowpile(inst, action.target)
			and Common.IsNearSnowpile(inst, action.target) then
			return "ms_frostcrest_forage"
		end
	end)

	local doattack = sg.events.doattack
	if doattack ~= nil then
		local old_doattack = doattack.fn
		doattack.fn = function(inst, data)
			if inst.prefab == "ms_frostcrest" then
				return
			end
			return old_doattack(inst, data)
		end
	end
end)
