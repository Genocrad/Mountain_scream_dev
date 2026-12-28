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

-- What each bird eats. Like the vanilla birds, they do not walk around looking
-- for food: they are attracted when they land (the item must have a bait
-- component) and they leave the same items behind when they fly away.
M.FOODS = {
	ms_kea = {
		seeds = true,
		mountain_wooden_box = true,
	},
	ms_laughcrest = {
		twigs = true,
		cutgrass = true,
	},
	ms_rockdove = {
		rocks = true,
		flint = true,
	},
	ms_frostcrest = {
		berries = true,
		berries_juicy = true,
	},
}

-- Items the small birds may leave behind when they fly away. Both items of a
-- bird have the same weight.
M.LEAVINGS = {
	ms_kea = { "seeds", "mountain_wooden_box" },
	ms_laughcrest = { "twigs", "cutgrass" },
	ms_rockdove = { "rocks", "flint" },
}

-- Vanilla items that do not have a bait component yet but are bait for the
-- mountain birds, so that they can be placed in a bird trap.
M.EXTRA_BAIT_PREFABS = { "twigs", "cutgrass" }

local ITEM_CANT_TAGS = { "INLIMBO", "outofreach", "NOCLICK", "FX" }
local DANGER_TAGS = { "scarytoprey" }

function M.IsMountainWorld()
	return TheWorld ~= nil and TheWorld:HasTag("mountain_scream_dungeons")
end

-- The bird that a bird trap with this bait is meant to catch.
function M.GetBirdForBait(bait_prefab)
	for _, prefab in ipairs({ "ms_kea", "ms_laughcrest", "ms_rockdove" }) do
		if M.FOODS[prefab][bait_prefab] then
			return prefab
		end
	end
	return nil
end

-- A bird trap only catches a mountain bird when the bait matches that bird.
-- Other animals are not restricted.
function M.CanTrapBird(bird, bait)
	if not M.SMALL_BIRDS[bird.prefab] then
		return true
	end
	return bait ~= nil and bait:IsValid() and M.FOODS[bird.prefab][bait.prefab] == true
end

function M.IsCaveNight()
	if TheWorld ~= nil and (TheWorld:HasTag("cave") or TheWorld:HasTag("mountain_scream_dungeons")) then
		return TheWorld.state.iscavenight
	end
	return TheWorld.state.isnight
end

-- Mountain floors use the cave clock, but they are open air. Birds there
-- should sleep and wake with day and night, the same way forest birds do.
-- The cave floors still use the cave light check.
function M.IsMountainOutdoor(inst)
	if not M.IsMountainWorld() then
		return false
	end
	if inst == nil then
		return true
	end
	local x, _, z = inst.Transform:GetWorldPosition()
	local level = M.GetLevel(x, z)
	return level == nil or level < (TUNING.MS_CAVES_START or 10)
end

function M.SleepTest(inst)
	if M.IsMountainOutdoor(inst) then
		return StandardSleepChecks(inst) and M.IsCaveNight()
	end
	local watchlight = inst.LightWatcher ~= nil or (inst.components.sleeper ~= nil and inst.components.sleeper.watchlight)
	return StandardSleepChecks(inst)
		and M.IsCaveNight()
		and (not watchlight or not inst:IsInLight())
end

function M.WakeTest(inst)
	if M.IsMountainOutdoor(inst) then
		return StandardWakeChecks(inst) or not M.IsCaveNight()
	end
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

function M.IsDietFood(bird, item)
	if item == nil or not item:IsValid() or bird == nil then
		return false
	end
	local foods = M.FOODS[bird.prefab]
	return foods ~= nil and foods[item.prefab] == true
end

function M.IsHeldBird(bird)
	if bird == nil then
		return false
	end
	local inventoryitem = bird.components.inventoryitem
	if inventoryitem ~= nil then
		return inventoryitem:IsHeld()
	end
	local replica = bird.replica ~= nil and bird.replica.inventoryitem or nil
	return replica ~= nil and replica:IsHeld()
end

-- Feeding a bird that is sitting in the inventory. Ground checks do not apply.
function M.CanInventoryFeed(bird, item)
	return bird ~= nil
		and M.SMALL_BIRDS[bird.prefab] == true
		and M.IsHeldBird(bird)
		and M.IsDietFood(bird, item)
end

function M.IsFoodFor(bird, item)
	if item == nil or not item:IsValid() or bird == nil then
		return false
	end
	if not M.IsDietFood(bird, item) then
		return false
	end
	if item:IsInLimbo() or item:HasTag("INLIMBO") then
		return false
	end
	if item.components.inventoryitem ~= nil and item.components.inventoryitem:IsHeld() then
		return false
	end
	-- The wooden box has no edible component, but the kea still eats it.
	if item.components.inventoryitem == nil then
		return false
	end
	return item:IsOnValidGround()
end

function M.IsDangerNearby(x, y, z, bird)
	if bird ~= nil and bird.prefab == "ms_frostcrest" then
		-- Frostcrests scare prey, but they do not scare themselves or each other.
		local ents = TheSim:FindEntities(x, y, z, 8, DANGER_TAGS)
		for _, ent in ipairs(ents) do
			if not ent:HasTag("ms_frostcrest") then
				return true
			end
		end
		return false
	end
	return TheSim:CountEntities(x, y, z, 8, DANGER_TAGS) > 0
end

-- Only the frostcrest looks for food; the small birds do not.
function M.FindFood(bird, radius)
	local x, y, z = bird.Transform:GetWorldPosition()
	local ents = TheSim:FindEntities(x, y, z, radius, nil, ITEM_CANT_TAGS)
	local best = nil
	local bestdsq = math.huge
	for _, item in ipairs(ents) do
		if M.IsFoodFor(bird, item) then
			local ix, iy, iz = item.Transform:GetWorldPosition()
			if not M.IsDangerNearby(ix, iy, iz, bird) then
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

local SNOWPILE_TAGS = { "snowpile" }
local SNOWPILE_CANT_TAGS = { "INLIMBO", "NOCLICK", "FX" }

function M.IsSnowpilePresent(pile)
	if pile == nil or not pile:IsValid() or pile:IsInLimbo()
		or pile:HasAnyTag("INLIMBO", "NOCLICK")
		or pile._falling or pile._digging or pile._removing then
		return false
	end
	if pile.prefab == "mountain_snowpile" then
		return true
	end
	if pile.prefab == "avalanche_snowpile" then
		return (pile.pile_stage or 0) > 0 and pile.entity:IsVisible()
	end
	return false
end

function M.CanForageSnowpile(bird, pile)
	if not M.IsSnowpilePresent(pile) then
		return false
	end
	local now = GetTime()
	if pile._ms_forage_cooldown ~= nil and now < pile._ms_forage_cooldown then
		return false
	end
	if bird._ms_ignored_snowpiles ~= nil then
		local until_time = bird._ms_ignored_snowpiles[pile]
		if until_time ~= nil and now < until_time then
			return false
		end
	end
	local other = pile._ms_forager
	if other ~= nil and other ~= bird and other:IsValid()
		and other.sg ~= nil and other.sg:HasStateTag("ms_foraging") then
		return false
	end
	return true
end

function M.IsNearSnowpile(bird, pile)
	local radius = pile:GetPhysicsRadius(1.5) + bird:GetPhysicsRadius(0.25) + 1
	return bird:GetDistanceSqToInst(pile) <= radius * radius
end

function M.FindSnowpile(bird, radius)
	local x, y, z = bird.Transform:GetWorldPosition()
	local level = M.GetLevel(x, z)
	local ents = TheSim:FindEntities(x, y, z, radius, SNOWPILE_TAGS, SNOWPILE_CANT_TAGS)
	local best = nil
	local bestdsq = math.huge
	for _, pile in ipairs(ents) do
		if M.CanForageSnowpile(bird, pile) then
			local px, py, pz = pile.Transform:GetWorldPosition()
			if M.GetLevel(px, pz) == level and not M.IsDangerNearby(px, py, pz, bird) then
				local dsq = bird:GetDistanceSqToInst(pile)
				if dsq < bestdsq then
					best = pile
					bestdsq = dsq
				end
			end
		end
	end
	return best
end

local function AcceptDietFood(inst, food, old_fn, ...)
	-- Inventory feeding uses the same foods as the bird's diet. The ground
	-- test rejects held items, which is why a bird in the equipment slot
	-- could not be fed.
	if M.CanInventoryFeed(inst, food) then
		if food.components.edible == nil then
			return true
		end
		return old_fn(...)
	end
	if not M.IsFoodFor(inst, food) then
		return false
	end
	if food.components.edible == nil then
		return true
	end
	return old_fn(...)
end

function M.RestrictDiet(inst)
	local eater = inst.components.eater
	if eater == nil then
		return
	end
	local old_can_eat = eater.CanEat
	local old_prefers = eater.PrefersToEat
	local old_eat = eater.Eat
	eater.CanEat = function(self, food, ...)
		return AcceptDietFood(self.inst, food, old_can_eat, self, food, ...)
	end
	eater.PrefersToEat = function(self, food, ...)
		return AcceptDietFood(self.inst, food, old_prefers, self, food, ...)
	end
	-- Vanilla Eat requires an edible component. The wooden box has none.
	eater.Eat = function(self, food, feeder, ...)
		if food ~= nil
			and food.components.edible == nil
			and M.CanInventoryFeed(self.inst, food) then
			M.ConsumeOne(food)
			if self.inst.components.perishable ~= nil then
				self.inst.components.perishable:SetPercent(1)
			end
			self.inst:PushEvent("oneat", { food = food, feeder = feeder })
			self.lasteattime = GetTime()
			return true
		end
		return old_eat(self, food, feeder, ...)
	end
	-- Each bite removes a single item from a stack.
	eater.eatwholestack = false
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

-- Chooser for the periodicspawner of a small bird. The vanilla birds call it
-- when they fly away (20% chance), so these items are left behind then.
function M.MakeLeavingChooser(bird_prefab)
	local choices = M.LEAVINGS[bird_prefab]
	return function()
		return choices[math.random(#choices)]
	end
end

return M
