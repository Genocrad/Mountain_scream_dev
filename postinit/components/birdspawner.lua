local AddComponentPostInit = AddComponentPostInit
local Common = require("ms_birds_common")

AddComponentPostInit("birdspawner", function(self)
	if not Common.IsMountainWorld() then
		return
	end

	local function GetMountainSpawner()
		if TheWorld.components.ms_birdspawner == nil then
			TheWorld:AddComponent("ms_birdspawner")
		end
		return TheWorld.components.ms_birdspawner
	end

	-- Replace vanilla bird selection so crows and other vanilla birds do not
	-- appear in the mountain world, including birds created by traps.
	self.SpawnBird = function(_, spawnpoint, ignorebait)
		if spawnpoint == nil then
			return nil
		end
		return GetMountainSpawner():SpawnBird(spawnpoint)
	end

	self.SpawnBirdCorpse = function(_, spawnpoint)
		if spawnpoint == nil then
			return nil
		end
		local corpse = GetMountainSpawner():SpawnCorpse(spawnpoint)
		if corpse ~= nil and corpse.sg ~= nil then
			corpse.sg.mem.nolunarmutate = true
		end
		return corpse
	end
end)
