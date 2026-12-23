local Common = require("ms_birds_common")

-- A rockdove in a bird cage lives on stones:
--   flint / rocks  -> accepted, the bird's durability (its "perish" percent) is refilled
--   meat           -> accepted, a stone egg drops, the durability is NOT refilled
--   anything else  -> refused (including seeds)
-- The other birds keep the vanilla cage behaviour.

local STONE_EGG = "ms_stone_egg"

-- Same exclusions as the vanilla cage; eggs are "meat" and would be farmed forever.
local INVALID_MEAT = {
	bird_egg = true,
	bird_egg_cooked = true,
	rottenegg = true,
	woby_treat = true,
}

local function GetRockdove(cage)
	local occupiable = cage.components.occupiable
	local bird = occupiable ~= nil and occupiable:GetOccupant() or nil
	if bird ~= nil and bird:IsValid() and bird.prefab == "ms_rockdove" then
		return bird
	end
	return nil
end

local function IsStoneFood(item)
	return Common.FOODS.ms_rockdove[item.prefab] == true
end

local function IsMeat(item)
	local edible = item.components.edible
	return edible ~= nil and edible.foodtype == FOODTYPE.MEAT and not INVALID_MEAT[item.prefab]
end

local function Digest(cage, is_stone)
	if not cage:IsValid() then
		return
	end
	if is_stone then
		local bird = GetRockdove(cage)
		if bird ~= nil and bird.components.perishable ~= nil then
			bird.components.perishable:SetPercent(1)
		end
	else
		cage.components.lootdropper:SpawnLootPrefab(STONE_EGG)
	end
end

AddPrefabPostInit("birdcage", function(inst)
	if not TheWorld.ismastersim then
		return
	end

	local trader = inst.components.trader
	if trader == nil then
		return
	end

	local old_test = trader.test
	trader.test = function(cage, item, giver, ...)
		if GetRockdove(cage) == nil then
			return old_test == nil or old_test(cage, item, giver, ...)
		end
		return IsStoneFood(item) or IsMeat(item)
	end

	local old_onaccept = trader.onaccept
	trader.onaccept = function(cage, giver, item, ...)
		if GetRockdove(cage) == nil then
			if old_onaccept ~= nil then
				old_onaccept(cage, giver, item, ...)
			end
			return
		end

		if cage.components.sleeper ~= nil and cage.components.sleeper:IsAsleep() then
			cage.components.sleeper:WakeUp()
		end

		-- Same peck animations as the vanilla cage.
		cage.AnimState:PlayAnimation("peck")
		cage.AnimState:PushAnimation("peck")
		cage.AnimState:PushAnimation("peck")
		cage.AnimState:PushAnimation("hop")
		cage.AnimState:PushAnimation("idle" .. (cage.CAGE_STATE or "_bird"), true)

		-- The item is gone by the time the task runs, so decide now.
		cage:DoTaskInTime(60 * FRAMES, Digest, IsStoneFood(item))
	end
end)
