local Common = require("ms_birds_common")

-- Twigs and cut grass are food for the laughcrest, but vanilla gives them no
-- bait component, so they could not be put in a bird trap.
for _, prefab in ipairs(Common.EXTRA_BAIT_PREFABS) do
	AddPrefabPostInit(prefab, function(inst)
		if not TheWorld.ismastersim or not Common.IsMountainWorld() then
			return
		end
		if inst.components.bait == nil then
			inst:AddComponent("bait")
		end
	end)
end

local TRAP_NO_TAGS = { "INLIMBO", "untrappable" }

local function CheckTrappable(guy)
	return guy.components.health == nil or not guy.components.health:IsDead()
end

-- Same as the vanilla off screen catch of the bird trap, but the bird depends
-- on the bait and the mountain bird spawner is used (it also exists in the cave
-- world, which has no vanilla birdspawner).
local function CatchOffScreen(inst)
	inst._sleeptask = nil
	local trap = inst.components.trap
	local spawner = TheWorld.components.ms_birdspawner
	if inst:IsInLimbo() or trap == nil or spawner == nil or not trap:IsBaited() or math.random() >= 0.5 then
		return
	end
	local pos = inst:GetPosition()
	local bird = spawner:SpawnBirdForBait(pos, trap.bait.prefab)
	if bird ~= nil then
		bird.Physics:Teleport(pos:Get())
		bird:ReturnToScene()
		trap.target = bird
		trap:DoSpring()
		inst.sg:GoToState("full")
	end
end

AddPrefabPostInit("birdtrap", function(inst)
	if not TheWorld.ismastersim or not Common.IsMountainWorld() then
		return
	end

	local trap = inst.components.trap
	if trap ~= nil then
		-- A mountain bird only walks into the trap when it holds its own bait.
		trap.OnUpdate = function(self, dt)
			if not self.isset then
				return
			end
			local target = FindEntity(self.inst, self.range, function(guy)
				return CheckTrappable(guy) and Common.CanTrapBird(guy, self.bait)
			end, { self.targettag }, TRAP_NO_TAGS)
			if target ~= nil then
				self:DoTriggerOn(target)
			end
		end
	end

	inst.OnEntitySleep = function(trap_inst)
		if trap_inst._sleeptask ~= nil then
			trap_inst._sleeptask:Cancel()
		end
		trap_inst._sleeptask = trap_inst:DoTaskInTime(1, CatchOffScreen)
	end
end)
