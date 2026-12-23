-- Shared helpers for the mountain birds.

local M = {}

M.SMALL_BIRDS = {
	ms_kea = true,
	ms_laughcrest = true,
	ms_rockdove = true,
}

M.ALL_BIRDS = {
	ms_kea = true,
	ms_laughcrest = true,
	ms_rockdove = true,
	ms_frostcrest = true,
}

function M.GetBirdBuild(prefab)
	if M.SMALL_BIRDS[prefab] then
		return prefab .. "_build"
	end
	return prefab
end

function M.IsMountainBirdBuild(build)
	if build == nil then
		return false
	end
	if M.ALL_BIRDS[build] then
		return true
	end
	local prefab = build:match("^(.*)_build$")
	return prefab ~= nil and M.SMALL_BIRDS[prefab] == true
end

M.FOODS = {
	ms_kea = {
		seeds = true,
	},
	ms_laughcrest = {
		twigs = true,
		cutgrass = true,
	},
	ms_rockdove = {
		rocks = true,
		flint = true,
		goldnugget = true,
		nitre = true,
		ms_copper_ore = true,
		ms_alu_ore = true,
		ms_coal = true,
		ms_geode_ore = true,
		mountain_suspicious_ore = true,
	},
	ms_frostcrest = {
		berries = true,
		berries_juicy = true,
	},
}

-- Items these birds can leave behind when they arrive.
M.LEAVINGS = {
	ms_laughcrest = { "twigs", "cutgrass" },
	ms_rockdove = {
		"rocks",
		"flint",
		"flint",
		"goldnugget",
		"nitre",
		"ms_copper_ore",
		"ms_alu_ore",
		"ms_coal",
	},
}

local ITEM_CANT_TAGS = { "INLIMBO", "outofreach", "NOCLICK", "FX" }
local DANGER_TAGS = { "scarytoprey" }

function M.IsMountainWorld()
	return TheWorld ~= nil and TheWorld:HasTag("mountain_scream_dungeons")
end

function M.IsCaveNight()
	if TheWorld ~= nil and (TheWorld:HasTag("cave") or TheWorld:HasTag("mountain_scream_dungeons")) then
		return TheWorld.state.iscavenight
	end
	return TheWorld.state.isnight
end

function M.SleepTest(inst)
	local watchlight = inst.LightWatcher ~= nil or (inst.components.sleeper ~= nil and inst.components.sleeper.watchlight)
	return StandardSleepChecks(inst)
		and M.IsCaveNight()
		and (not watchlight or not inst:IsInLight())
end

function M.WakeTest(inst)
	local watchlight = inst.LightWatcher ~= nil or (inst.components.sleeper ~= nil and inst.components.sleeper.watchlight)
	return StandardWakeChecks(inst)
		or (not M.IsCaveNight() and (not watchlight or inst:IsInLight()))
end

function M.GetLevel(x, z)
	local overwatch = TheWorld.net ~= nil and TheWorld.net.components.dungeonmapoverwatch or nil
	if overwatch == nil or overwatch.GetNearestLevel == nil then
		return nil
	end
	return overwatch:GetNearestLevel(x, 0, z)
end

local function GetGroundTile(x, z)
	local tile = TheWorld.Map:GetTileAtPoint(x, 0, z)
	if tile == WORLD_TILES.MS_SNOW and TheWorld.components.undertile ~= nil then
		local tx, ty = TheWorld.Map:GetTileXYAtPoint(x, 0, z)
		local under = TheWorld.components.undertile:GetTileUnderneath(tx, ty)
		if under ~= nil then
			return under
		end
	end
	return tile
end

-- Returns the list of birds allowed at this point, or nil when no mountain bird
-- should appear there. Side caves, the snow-free cave floors and areas outside
-- the mountain floors are excluded.
function M.GetBirdsForPoint(x, z)
	local level = M.GetLevel(x, z)
	if level == nil or level >= (TUNING.MS_CAVES_START or 10) then
		return nil
	end

	local tile = GetGroundTile(x, z)
	if tile == WORLD_TILES.MS_CAVE_FLOOR or tile == WORLD_TILES.MS_CAVE then
		return nil
	end

	if tile == WORLD_TILES.MS_MOUNTAIN_LOW or tile == WORLD_TILES.MS_MOUNTAIN_LOW_2 then
		if level <= 3 then
			return { "ms_kea", "ms_laughcrest" }
		end
		return nil
	end

	if tile == WORLD_TILES.MS_MOUNTAIN_HIGH or tile == WORLD_TILES.ROCKY then
		if level >= 4 and level <= 6 then
			return { "ms_laughcrest", "ms_rockdove" }
		end
		return nil
	end

	if tile == WORLD_TILES.MS_PERMAFROST then
		if level >= 7 and level <= 8 then
			return { "ms_frostcrest" }
		end
		return nil
	end

	return nil
end

function M.IsFoodFor(bird, item)
	if item == nil or not item:IsValid() or bird == nil then
		return false
	end
	local foods = M.FOODS[bird.prefab]
	if foods == nil or not foods[item.prefab] then
		return false
	end
	if item:IsInLimbo() or item:HasTag("INLIMBO") then
		return false
	end
	if item.components.inventoryitem ~= nil and item.components.inventoryitem:IsHeld() then
		return false
	end
	-- Copper and aluminium ore have no edible component, but the rock dove still eats them.
	if item.components.inventoryitem == nil then
		return false
	end
	return item:IsOnValidGround()
end

function M.IsDangerNearby(x, y, z)
	return TheSim:CountEntities(x, y, z, 8, DANGER_TAGS) > 0
end

function M.FindFood(bird, radius)
	local x, y, z = bird.Transform:GetWorldPosition()
	local ents = TheSim:FindEntities(x, y, z, radius, nil, ITEM_CANT_TAGS)
	local best = nil
	local bestdsq = math.huge
	for _, item in ipairs(ents) do
		if M.IsFoodFor(bird, item) then
			local ix, iy, iz = item.Transform:GetWorldPosition()
			if not M.IsDangerNearby(ix, iy, iz) then
				local dsq = bird:GetDistanceSqToInst(item)
				if dsq < bestdsq then
					best = item
					bestdsq = dsq
				end
			end
		end
	end
	return best
end

function M.RestrictDiet(inst)
	local eater = inst.components.eater
	if eater == nil then
		return
	end
	local old_can_eat = eater.CanEat
	local old_prefers = eater.PrefersToEat
	eater.CanEat = function(self, food, ...)
		if not M.IsFoodFor(self.inst, food) then
			return false
		end
		if food.components.edible == nil then
			return true
		end
		return old_can_eat(self, food, ...)
	end
	eater.PrefersToEat = function(self, food, ...)
		if not M.IsFoodFor(self.inst, food) then
			return false
		end
		if food.components.edible == nil then
			return true
		end
		return old_prefers(self, food, ...)
	end
	-- Each bite removes a single item from a stack.
	eater.eatwholestack = false
end

local function CountNearby(x, z, prefab, radius)
	local count = 0
	for _, ent in ipairs(TheSim:FindEntities(x, 0, z, radius, nil, ITEM_CANT_TAGS)) do
		if ent.prefab == prefab then
			count = count + 1
		end
	end
	return count
end

-- Removes one item from a target that has no edible component.
function M.ConsumeOne(item)
	if item == nil or not item:IsValid() then
		return
	end
	if item.components.stackable ~= nil then
		local taken = item.components.stackable:Get(1)
		if taken ~= nil and taken:IsValid() then
			taken:Remove()
		end
	else
		item:Remove()
	end
end

function M.TryDropLeaving(inst)
	local choices = M.LEAVINGS[inst.prefab]
	if choices == nil or not inst._ms_arrived_from_sky then
		return
	end
	inst._ms_arrived_from_sky = nil

	if math.random() > (TUNING.BIRD_LEAVINGS_CHANCE or 0.2) then
		return
	end

	local x, y, z = inst.Transform:GetWorldPosition()
	-- Do not pile up items where the same food is already lying around.
	if M.FindFood(inst, 3) ~= nil then
		return
	end

	local prefab = choices[math.random(#choices)]
	if CountNearby(x, z, prefab, 20) >= 2 then
		return
	end

	local item = SpawnPrefab(prefab)
	if item == nil then
		return
	end
	local angle = math.random() * TWOPI
	local dist = 0.4 + math.random() * 0.6
	local px = x + math.cos(angle) * dist
	local pz = z - math.sin(angle) * dist
	if not TheWorld.Map:IsPassableAtPoint(px, 0, pz) then
		px, pz = x, z
	end
	item.Transform:SetPosition(px, 0, pz)
	if item.Physics ~= nil then
		item.Physics:SetVel(math.cos(angle) * 1.5, 3, -math.sin(angle) * 1.5)
	end
end

return M
