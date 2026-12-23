local Common = require("ms_birds_common")

-- Mountain birds in a bird cage:
--   kea / laughcrest keep the vanilla seed, crop and meat feeding
--   rockdove still uses the vanilla crop and seed feeding, without the refill
--   each bird also accepts its own diet, which refills durability
--   rockdove meat still drops a stone egg and does not refill durability

local STONE_EGG = "ms_stone_egg"

-- Same exclusions as the vanilla cage; eggs are "meat" and would be farmed forever.
local INVALID_MEAT = {
	bird_egg = true,
	bird_egg_cooked = true,
	rottenegg = true,
	woby_treat = true,
}

local function GetOccupant(cage)
	local occupiable = cage.components.occupiable
	local bird = occupiable ~= nil and occupiable:GetOccupant() or nil
	if bird ~= nil and bird:IsValid() then
		return bird
	end
	return nil
end

local function GetMountainBird(cage)
	local bird = GetOccupant(cage)
	if bird ~= nil and Common.SMALL_BIRDS[bird.prefab] then
		return bird
	end
	return nil
end

local function IsDietPrefabName(bird, prefab)
	if bird == nil or prefab == nil then
		return false
	end
	local foods = Common.FOODS[bird.prefab]
	return foods ~= nil and foods[prefab] == true
end

local function IsDietPrefab(bird, item)
	return item ~= nil and IsDietPrefabName(bird, item.prefab)
end

local function IsMeat(item)
	if item == nil or item.prefab == nil or INVALID_MEAT[item.prefab] then
		return false
	end
	local edible = item.components.edible
	return edible ~= nil and edible.foodtype == FOODTYPE.MEAT
end

local function GetHunger(bird)
	return (bird ~= nil and bird.components.perishable ~= nil and bird.components.perishable:GetPercent()) or 1
end

local function PlayFeedAnims(cage)
	if cage.components.sleeper ~= nil and cage.components.sleeper:IsAsleep() then
		cage.components.sleeper:WakeUp()
	end

	cage.AnimState:PlayAnimation("peck")
	cage.AnimState:PushAnimation("peck")
	cage.AnimState:PushAnimation("peck")
	cage.AnimState:PushAnimation("hop")
	cage.AnimState:PushAnimation("idle" .. (cage.CAGE_STATE or "_bird"), true)
end

local function DigestDietFood(cage)
	if not cage:IsValid() then
		return
	end
	local bird = GetMountainBird(cage)
	if bird ~= nil and bird.components.perishable ~= nil then
		bird.components.perishable:SetPercent(1)
	end
end

local function DigestStoneEgg(cage)
	if not cage:IsValid() then
		return
	end
	cage.components.lootdropper:SpawnLootPrefab(STONE_EGG)
end

-- Vanilla digestion refills the bird after the peck, so put the old durability back.
local function RestoreRockdoveDurability(cage, bird, percent)
	if bird ~= nil and bird:IsValid() and bird.components.perishable ~= nil and percent ~= nil then
		bird.components.perishable:SetPercent(percent)
	end
end

local function MountainCageShouldSleep(cage)
	local bird = GetOccupant(cage)
	if bird == nil or bird.components.sleeper == nil or GetHunger(bird) < 0.33 then
		return false
	end
	if Common.IsMountainOutdoor(cage) then
		return Common.IsCaveNight()
	end
	return DefaultSleepTest(bird)
end

local function MountainCageShouldWake(cage)
	local bird = GetOccupant(cage)
	if GetHunger(bird) < 0.33 then
		return true
	end
	if bird == nil then
		return true
	end
	if Common.IsMountainOutdoor(cage) then
		return not Common.IsCaveNight()
	end
	return DefaultWakeTest(bird)
end

local function ApplyMountainCageSleep(cage)
	if not Common.IsMountainWorld() or cage.components.sleeper == nil then
		return
	end
	cage.components.sleeper:SetSleepTest(MountainCageShouldSleep)
	cage.components.sleeper:SetWakeTest(MountainCageShouldWake)
end

AddPrefabPostInit("birdcage", function(inst)
	if not TheWorld.ismastersim then
		return
	end

	local occupiable = inst.components.occupiable
	if occupiable ~= nil then
		local old_onoccupied = occupiable.onoccupied
		occupiable.onoccupied = function(cage, bird, ...)
			if old_onoccupied ~= nil then
				old_onoccupied(cage, bird, ...)
			end
			ApplyMountainCageSleep(cage)
		end
	end
	ApplyMountainCageSleep(inst)

	local trader = inst.components.trader
	if trader == nil then
		return
	end

	local old_test = trader.test
	trader.test = function(cage, item, giver, ...)
		local bird = GetMountainBird(cage)
		local vanilla = old_test == nil or old_test(cage, item, giver, ...)
		cage._ms_cage_vanilla_food = vanilla
		cage._ms_cage_food_prefab = item ~= nil and item.prefab or nil
		cage._ms_cage_food_meat = IsMeat(item)
		if bird == nil then
			return vanilla
		end
		if IsDietPrefab(bird, item) then
			return true
		end
		return vanilla
	end

	local old_onaccept = trader.onaccept
	trader.onaccept = function(cage, giver, item, ...)
		local bird = GetMountainBird(cage)
		if bird == nil then
			cage._ms_cage_vanilla_food = nil
			cage._ms_cage_food_prefab = nil
			cage._ms_cage_food_meat = nil
			if old_onaccept ~= nil then
				old_onaccept(cage, giver, item, ...)
			end
			return
		end

		local vanilla_food = cage._ms_cage_vanilla_food
		local food_prefab = cage._ms_cage_food_prefab or (item ~= nil and item.prefab or nil)
		local meat = cage._ms_cage_food_meat or IsMeat(item)
		cage._ms_cage_vanilla_food = nil
		cage._ms_cage_food_prefab = nil
		cage._ms_cage_food_meat = nil

		if bird.prefab == "ms_rockdove" and meat then
			PlayFeedAnims(cage)
			cage:DoTaskInTime(60 * FRAMES, DigestStoneEgg)
			return
		end

		-- Crops and seeds stay on the vanilla cage, including the seed drop.
		-- The rockdove just does not keep the durability refill.
		if bird.prefab == "ms_rockdove" and vanilla_food then
			local percent = bird.components.perishable ~= nil and bird.components.perishable:GetPercent() or nil
			if old_onaccept ~= nil then
				old_onaccept(cage, giver, item, ...)
			end
			cage:DoTaskInTime(61 * FRAMES, RestoreRockdoveDurability, bird, percent)
			return
		end

		if IsDietPrefabName(bird, food_prefab) and not vanilla_food then
			PlayFeedAnims(cage)
			cage:DoTaskInTime(60 * FRAMES, DigestDietFood)
			return
		end

		if old_onaccept ~= nil then
			old_onaccept(cage, giver, item, ...)
		end
	end
end)
