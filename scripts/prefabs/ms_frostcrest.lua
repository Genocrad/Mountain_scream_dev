local Common = require("ms_birds_common")
local brain = require("brains/ms_frostcrestbrain")

local assets = {
	Asset("ANIM", "anim/ms_frostcrest.zip"),
	Asset("SOUND", "sound/buzzard.fsb"),
}

local prefabs = {
	"drumstick",
	"feather_robin_winter",
	"berries",
	"berries_juicy",
}

SetSharedLootTable("ms_frostcrest", {
	{ "drumstick", 1.00 },
	{ "drumstick", 1.00 },
	{ "feather_robin_winter", 1.00 },
})

local sounds = {
	taunt = "dontstarve_DLC001/creatures/buzzard/taunt",
	squack = "dontstarve_DLC001/creatures/buzzard/squack",
	flap = "dontstarve_DLC001/creatures/buzzard/flap",
	attack = "dontstarve_DLC001/creatures/buzzard/attack",
	flyout = "dontstarve_DLC001/creatures/buzzard/flyout",
	hop = "dontstarve_DLC001/creatures/buzzard/hurt",
	death = "dontstarve_DLC001/creatures/buzzard/death",
	distant = "dontstarve_DLC001/creatures/buzzard/distant",
}

local function OnAttacked(inst)
	if inst.components.health ~= nil and not inst.components.health:IsDead() then
		inst.shouldGoAway = true
	end
end

local function OnHealthDelta(inst, data)
	if data ~= nil and data.newpercent ~= nil and data.oldpercent ~= nil
		and data.newpercent < data.oldpercent then
		OnAttacked(inst)
	end
end

local function OnPreLoad(inst)
	local x, y, z = inst.Transform:GetWorldPosition()
	if y > 0 then
		inst.Transform:SetPosition(x, 0, z)
	end
end

local function OnEntitySleep(inst)
	if inst.components.combat ~= nil then
		inst.components.combat:SetTarget(nil)
	end
	if inst:IsAsleep() and not inst:IsInLimbo() then
		inst:DoTaskInTime(0, function()
			if inst:IsValid() and inst:IsAsleep() then
				inst:Remove()
			end
		end)
	end
end

local function fn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddAnimState()
	inst.entity:AddSoundEmitter()
	inst.entity:AddDynamicShadow()
	inst.entity:AddMiniMapEntity()
	inst.entity:AddNetwork()

	inst.MiniMapEntity:SetIcon("ms_frostcrest.tex")
	inst.MiniMapEntity:SetCanUseCache(false)

	inst.DynamicShadow:SetSize(1.25, 0.75)
	inst.Transform:SetFourFaced()

	MakeCharacterPhysics(inst, 15, 0.25)

	inst.AnimState:SetBank("ms_frostcrest")
	inst.AnimState:SetBuild("ms_frostcrest")
	inst.AnimState:PlayAnimation("idle", true)

	inst:AddTag("ms_frostcrest")
	inst:AddTag("ms_mountain_bird")
	inst:AddTag("animal")
	inst:AddTag("scarytoprey")

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	inst.sounds = sounds
	inst._ms_forage_time = GetTime() + 2 + math.random() * 2
	inst.lunar_mutation_chance = 0
	inst.gestalt_possession_chance = 0

	inst:AddComponent("health")
	inst.components.health:SetMaxHealth(200)

	inst:AddComponent("combat")
	local combat = inst.components.combat
	-- Keep combat so the bird can still be attacked, but never let it fight.
	combat:SetShouldAggroFn(function()
		return false
	end)
	combat.TryAttack = function()
		return false
	end
	combat.DoAttack = function()
	end

	inst.components.combat:SetDefaultDamage(0)
	inst.components.combat:SetRange(TUNING.BUZZARD_ATTACK_RANGE)
	inst.components.combat.hiteffectsymbol = "buzzard_body"
	inst.components.combat:SetAttackPeriod(TUNING.BUZZARD_ATTACK_PERIOD)
	inst.components.combat:SetHurtSound("dontstarve_DLC001/creatures/buzzard/hurt")

	inst:AddComponent("eater")
	inst.components.eater:SetDiet({ FOODTYPE.VEGGIE }, { FOODTYPE.VEGGIE })
	Common.RestrictDiet(inst)

	inst:AddComponent("sleeper")
	inst.components.sleeper:SetResistance(4)
	inst.components.sleeper:SetSleepTest(Common.SleepTest)
	inst.components.sleeper:SetWakeTest(Common.WakeTest)

	inst:AddComponent("lootdropper")
	inst.components.lootdropper:SetChanceLootTable("ms_frostcrest")

	inst:AddComponent("inspectable")
	inst:AddComponent("knownlocations")
	inst:AddComponent("drownable")

	inst:ListenForEvent("attacked", OnAttacked)
	inst:ListenForEvent("healthdelta", OnHealthDelta)

	MakeMediumBurnableCharacter(inst, "buzzard_body")
	MakeMediumFreezableCharacter(inst, "buzzard_body")

	inst:AddComponent("locomotor")
	inst.components.locomotor.walkspeed = TUNING.BUZZARD_WALK_SPEED
	inst.components.locomotor.runspeed = TUNING.BUZZARD_RUN_SPEED

	inst:SetStateGraph("SGbuzzard")
	inst.sg.mem.nolunarmutate = true
	inst:SetBrain(brain)

	inst:AddComponent("hauntable")
	inst.components.hauntable:SetHauntValue(TUNING.HAUNT_MEDIUM)
	inst.components.hauntable.panicable = true

	inst.OnPreLoad = OnPreLoad
	inst.OnEntitySleep = OnEntitySleep

	return inst
end

return Prefab("ms_frostcrest", fn, assets, prefabs)
