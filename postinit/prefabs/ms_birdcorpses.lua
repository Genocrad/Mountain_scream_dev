local Common = require("ms_birds_common")

local function IsMountainCorpse(inst)
	local build = inst.AnimState:GetBuild()
	return build ~= nil and Common.ALL_BIRDS[build] == true
end

local function FadeInstead(inst, time)
	if inst.StartFadeTimer ~= nil then
		inst:StartFadeTimer(time or 10)
	end
end

local function DisableMountainCorpseMutation(inst)
	if inst.sg ~= nil then
		inst.sg.mem.nolunarmutate = true
	end
	inst.lunar_mutation_chance = 0
	inst.gestalt_possession_chance = 0

	local old_non_gestalt = inst.SetNonGestaltCorpse
	if old_non_gestalt ~= nil then
		inst.SetNonGestaltCorpse = function(corpse, ...)
			if IsMountainCorpse(corpse) then
				FadeInstead(corpse, 10)
				return
			end
			return old_non_gestalt(corpse, ...)
		end
	end

	local old_gestalt_timer = inst.StartGestaltTimer
	if old_gestalt_timer ~= nil then
		inst.StartGestaltTimer = function(corpse, time, ...)
			if IsMountainCorpse(corpse) then
				FadeInstead(corpse, time)
				return
			end
			return old_gestalt_timer(corpse, time, ...)
		end
	end

	local old_gestalt = inst.SetGestaltCorpse
	if old_gestalt ~= nil then
		inst.SetGestaltCorpse = function(corpse, ...)
			if IsMountainCorpse(corpse) then
				FadeInstead(corpse, 10)
				return
			end
			return old_gestalt(corpse, ...)
		end
	end

	local old_revive = inst.StartReviveMutateTimer
	if old_revive ~= nil then
		inst.StartReviveMutateTimer = function(corpse, time, ...)
			if IsMountainCorpse(corpse) then
				FadeInstead(corpse, time)
				return
			end
			return old_revive(corpse, time, ...)
		end
	end

	local old_mutation = inst.StartLunarMutation
	if old_mutation ~= nil then
		inst.StartLunarMutation = function(corpse, ...)
			if IsMountainCorpse(corpse) then
				return
			end
			return old_mutation(corpse, ...)
		end
	end

	local old_rift_mutation = inst.StartLunarRiftMutation
	if old_rift_mutation ~= nil then
		inst.StartLunarRiftMutation = function(corpse, ...)
			if IsMountainCorpse(corpse) then
				return
			end
			return old_rift_mutation(corpse, ...)
		end
	end

	inst:DoTaskInTime(0, function()
		if not inst:IsValid() or not IsMountainCorpse(inst) or inst.components.timer == nil then
			return
		end
		if inst.components.timer:TimerExists("revive_timer") then
			inst.components.timer:StopTimer("revive_timer")
			FadeInstead(inst, 10)
		end
		if inst.components.timer:TimerExists("spawn_gestalt") then
			inst.components.timer:StopTimer("spawn_gestalt")
			FadeInstead(inst, 10)
		end
	end)
end

AddPrefabPostInit("birdcorpse", function(inst)
	if TheWorld.ismastersim then
		DisableMountainCorpseMutation(inst)
	end
end)

AddPrefabPostInit("buzzardcorpse", function(inst)
	if TheWorld.ismastersim then
		DisableMountainCorpseMutation(inst)
	end
end)
