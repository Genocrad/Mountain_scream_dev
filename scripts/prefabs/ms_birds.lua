local Common = require("ms_birds_common")
local brain = require("brains/ms_birdbrain")

local function ShouldSleep(inst)
	return Common.SleepTest(inst) and not inst.sg:HasStateTag("flight")
end

local BIRD_TAGS = { "bird" }
local function OnAttacked(inst)
	local x, y, z = inst.Transform:GetWorldPosition()
	local ents = TheSim:FindEntities(x, y, z, 30, BIRD_TAGS)
	local num_friends = 0
	for _, bird in ipairs(ents) do
		if bird ~= inst then
			bird:PushEvent("gohome")
			num_friends = num_friends + 1
		end
		if num_friends > 5 then
			return
		end
	end
end

local function OnTrapped(inst, data)
	if data ~= nil and data.trapper ~= nil and data.trapper.settrapsymbols ~= nil then
		data.trapper.settrapsymbols(inst.trappedbuild)
	end
end

local function OnPutInInventory(inst)
	inst.sg:GoToState("idle")
end

local function OnDropped(inst)
	inst._ms_arrived_from_sky = nil
	inst.sg:GoToState("stunned")
end

-- Vanilla birds sometimes leave seeds when they fly away.
local function ChooseKeaItem()
	local mercy_items = { "flint", "flint", "flint", "twigs", "twigs", "cutgrass" }
	return mercy_items[math.random(#mercy_items)]
end

local function ChooseKeaSeeds()
	return not TheWorld.state.iswinter and "seeds" or nil
end

local function KeaLeaving(inst)
	if TheWorld.state.cycles <= 3 then
		return ChooseKeaSeeds()
	end

	local x, y, z = inst.Transform:GetWorldPosition()
	local players = FindPlayersInRange(x, y, z, 20, true)
	local oldestplayer = -1
	for _, player in ipairs(players) do
		if player.components.age ~= nil then
			local playerage = player.components.age:GetAgeInDays()
			if playerage > oldestplayer then
				oldestplayer = playerage
			end
		end
	end

	if oldestplayer >= 3 then
		local year = TheWorld.state.autumnlength + TheWorld.state.winterlength + TheWorld.state.springlength + TheWorld.state.summerlength
		if oldestplayer <= TheWorld.state.autumnlength then
			return ChooseKeaSeeds()
		elseif oldestplayer <= year then
			return math.random() <= GetEntitiesLuckChance(players, TUNING.BIRD_DROP_SEEDS_CHANCE_ONEYEAR, LuckFormulas.BirdDropItem) and ChooseKeaSeeds() or nil
		else
			return math.random() <= GetEntitiesLuckChance(players, TUNING.BIRD_DROP_SEEDS_CHANCE_PASTONEYEAR, LuckFormulas.BirdDropItem) and ChooseKeaSeeds() or nil
		end
	end

	return oldestplayer >= 0
		and math.random() <= GetEntitiesLuckChance(players, TUNING.BIRD_DROP_ITEM_BASE_CHANCE - oldestplayer * 0.1, LuckFormulas.BirdDropItem)
		and ChooseKeaItem()
		or ChooseKeaSeeds()
end

local function SetupKeaLoot(inst)
	inst.components.lootdropper:SetLootSetupFn(function(lootdropper)
		if math.random() < 0.5 then
			lootdropper:SetLoot({ "smallmeat" })
		else
			lootdropper:SetLoot({ "ms_feather_green" })
		end
	end)
end

local function SetupLaughcrestLoot(inst)
	inst.components.lootdropper:SetLootSetupFn(function(lootdropper)
		-- Previously one third small meat and two thirds feathers.
		if math.random() < 1 / 3 then
			lootdropper:SetLoot({ "smallmeat" })
		else
			lootdropper:SetLoot({ "ms_feather_brown" })
		end
	end)
end

local function SetupRockdoveLoot(inst)
	inst.components.lootdropper:SetLootSetupFn(function(lootdropper)
		if math.random() < 0.5 then
			lootdropper:SetLoot({ "smallmeat" })
		else
			lootdropper:SetLoot({ "rocks", "ms_feather_grey" })
		end
	end)
end

local DEFS = {
	ms_kea = {
		sound = "crow",
		icon = "ms_kea",
		diet = { FOODTYPE.SEEDS },
		loot = SetupKeaLoot,
		seeks_food = false,
		vanilla_leavings = true,
		prefabs = { "seeds", "smallmeat", "cookedsmallmeat", "flint", "twigs", "cutgrass", "ms_feather_green", "birdcorpse" },
	},
	ms_laughcrest = {
		sound = "robin",
		icon = "ms_laughcrest",
		diet = { FOODTYPE.ROUGHAGE },
		loot = SetupLaughcrestLoot,
		seeks_food = true,
		prefabs = { "twigs", "cutgrass", "smallmeat", "cookedsmallmeat", "ms_feather_brown", "birdcorpse" },
	},
	ms_rockdove = {
		sound = "crow",
		icon = "ms_rockdove",
		diet = { FOODTYPE.ELEMENTAL, FOODTYPE.BURNT },
		loot = SetupRockdoveLoot,
		seeks_food = true,
		prefabs = {
			"rocks", "flint", "goldnugget", "nitre",
			"ms_copper_ore", "ms_alu_ore", "ms_coal", "ms_geode_ore", "mountain_suspicious_ore",
			"smallmeat", "cookedsmallmeat", "ms_feather_grey", "birdcorpse",
		},
	},
}

local function MakeBird(name, def)
	local assets = {
		Asset("ANIM", "anim/" .. name .. ".zip"),
		Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
		Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
		Asset("SOUND", "sound/birds.fsb"),
	}

	local sounds = {
		takeoff = "dontstarve/birds/takeoff_" .. def.sound,
		chirp = "dontstarve/birds/chirp_" .. def.sound,
		flyin = "dontstarve/birds/flyin",
		death = "dontstarve/birds/death_" .. def.sound,
	}

	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddPhysics()
		inst.entity:AddAnimState()
		inst.entity:AddDynamicShadow()
		inst.entity:AddSoundEmitter()
		inst.entity:AddNetwork()

		inst.Physics:SetCollisionGroup(COLLISION.CHARACTERS)
		inst.Physics:SetCollisionMask(COLLISION.WORLD)
		inst.Physics:SetMass(1)
		inst.Physics:SetSphere(1)

		inst:AddTag("bird")
		inst:AddTag(name)
		inst:AddTag("ms_mountain_bird")
		inst:AddTag("smallcreature")
		inst:AddTag("likewateroffducksback")
		inst:AddTag("stunnedbybomb")
		inst:AddTag("noember")
		inst:AddTag("cookable")

		inst.Transform:SetTwoFaced()

		inst.AnimState:SetBank(name)
		inst.AnimState:SetBuild(Common.GetBirdBuild(name))
		inst.AnimState:PlayAnimation("idle")

		inst.DynamicShadow:SetSize(1, 0.75)
		inst.DynamicShadow:Enable(false)

		MakeFeedableSmallLivestockPristine(inst)

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		inst.sounds = sounds
		inst.trappedbuild = Common.GetBirdBuild(name)
		inst._ms_seeks_food = def.seeks_food
		inst.flyawaydistance = TUNING.BIRD_SEE_THREAT_DISTANCE

		-- Lunar hail mutation is disabled for these birds.
		inst.lunar_mutation_chance = 0
		inst.gestalt_possession_chance = 0
		inst:AddComponent("locomotor")
		inst.components.locomotor:EnableGroundSpeedMultiplier(false)
		inst.components.locomotor:SetTriggersCreep(false)
		inst:SetStateGraph("SGbird")
		inst.sg.mem.nolunarmutate = true

		inst:AddComponent("lootdropper")
		def.loot(inst)

		inst:AddComponent("occupier")

		inst:AddComponent("eater")
		inst.components.eater:SetDiet(def.diet, def.diet)
		Common.RestrictDiet(inst)

		inst:AddComponent("sleeper")
		inst.components.sleeper.watchlight = true
		inst.components.sleeper:SetSleepTest(ShouldSleep)
		inst.components.sleeper:SetWakeTest(Common.WakeTest)

		inst:AddComponent("inventoryitem")
		inst.components.inventoryitem.nobounce = true
		inst.components.inventoryitem.canbepickedup = false
		inst.components.inventoryitem.canbepickedupalive = true
		inst.components.inventoryitem:SetSinks(true)
		inst.components.inventoryitem.atlasname = MS_ITEMS_ATLAS
		inst.components.inventoryitem.imagename = def.icon

		inst:AddComponent("cookable")
		inst.components.cookable.product = "cookedsmallmeat"

		inst:AddComponent("health")
		inst.components.health:SetMaxHealth(TUNING.BIRD_HEALTH)
		inst.components.health.murdersound = "dontstarve/wilson/hit_animal"

		inst:AddComponent("inspectable")

		inst:AddComponent("combat")
		inst.components.combat.hiteffectsymbol = "crow_body"

		MakeSmallBurnableCharacter(inst, "crow_body")
		MakeTinyFreezableCharacter(inst, "crow_body")

		inst:SetBrain(brain)

		inst:AddComponent("hauntable")
		inst.components.hauntable:SetHauntValue(TUNING.HAUNT_TINY)
		inst.components.hauntable.panicable = true

		if def.vanilla_leavings and not GetGameModeProperty("disable_bird_mercy_items") then
			inst:AddComponent("periodicspawner")
			inst.components.periodicspawner:SetPrefab(KeaLeaving)
			inst.components.periodicspawner:SetDensityInRange(20, 2)
			inst.components.periodicspawner:SetMinimumSpacing(8)
		end

		inst:ListenForEvent("ontrapped", OnTrapped)
		inst:ListenForEvent("attacked", OnAttacked)

		local spawner = TheWorld.components.ms_birdspawner
		if spawner ~= nil then
			local function StopTracking(bird)
				spawner:StopTracking(bird)
			end
			inst:ListenForEvent("onremove", StopTracking)
			inst:ListenForEvent("enterlimbo", StopTracking)
			inst:ListenForEvent("death", StopTracking)
			spawner:StartTracking(inst)
		end

		local birdspawner = TheWorld.components.birdspawner
		if birdspawner ~= nil and spawner == nil then
			inst:ListenForEvent("onremove", birdspawner.StopTrackingFn)
			inst:ListenForEvent("enterlimbo", birdspawner.StopTrackingFn)
			inst:ListenForEvent("death", birdspawner.StopTrackingFn)
			birdspawner:StartTracking(inst)
		end

		MakeFeedableSmallLivestock(inst, TUNING.BIRD_PERISH_TIME, OnPutInInventory, OnDropped)

		return inst
	end

	return Prefab(name, fn, assets, def.prefabs)
end

return MakeBird("ms_kea", DEFS.ms_kea),
	MakeBird("ms_laughcrest", DEFS.ms_laughcrest),
	MakeBird("ms_rockdove", DEFS.ms_rockdove)
