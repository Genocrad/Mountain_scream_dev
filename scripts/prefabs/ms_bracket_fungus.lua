-- Bracket fungus: edible mushroom that weakens the eater.

local Common = require("ms_blowdart_common")
local FX = require("ms_blowdart_fx")

local WEAKNESS = Common.FUNGUS_WEAKNESS

local assets =
{
	Asset("ANIM", "anim/ms_bracket_fungus.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

local function IsLiving(target)
	return target ~= nil and target:IsValid()
		and target.components.health ~= nil
		and not IsEntityDeadOrGhost(target)
end

local function StopWeakness(inst)
	if inst:IsValid() and inst.components.debuff.target ~= nil then
		inst.components.debuff:Stop()
	end
end

local function CancelTimer(inst)
	if inst._task ~= nil then
		inst._task:Cancel()
		inst._task = nil
	end
end

local function ApplyWeakness(inst, target, multiplier, duration)
	CancelTimer(inst)
	inst._multiplier = multiplier
	inst._endtime = GetTime() + duration
	inst._task = inst:DoTaskInTime(duration, StopWeakness)

	-- Damage reduction is applied through Common.GetDamageMultiplier.
	target._ms_fungus_damage_mult = multiplier
	if target.components.locomotor ~= nil then
		target.components.locomotor:SetExternalSpeedMultiplier(inst, WEAKNESS, multiplier)
	end
end

local function Cleanup(inst, target)
	FX.Stop(inst)
	CancelTimer(inst)
	if target ~= nil and target:IsValid() and inst._multiplier ~= nil then
		target._ms_fungus_damage_mult = nil
		if target.components.locomotor ~= nil then
			target.components.locomotor:RemoveExternalSpeedMultiplier(inst, WEAKNESS)
		end
	end
	inst._multiplier = nil
end

local function OnAttached(inst, target, followsymbol, followoffset, data)
	inst.entity:SetParent(target.entity)
	inst.Transform:SetPosition(0, 0, 0)

	local function stop()
		StopWeakness(inst)
	end
	inst:ListenForEvent("death", stop, target)
	inst:ListenForEvent("onremove", stop, target)

	data = data or inst._loaded
	inst._loaded = nil
	if data == nil or not IsLiving(target) then
		inst:DoTaskInTime(0, StopWeakness)
		return
	end

	ApplyWeakness(inst, target, data.multiplier, data.duration)
	FX.Start(inst, target)
end

local function OnExtended(inst, target, followsymbol, followoffset, data)
	if data ~= nil and inst._multiplier ~= nil then
		-- The most recently eaten fungus replaces the previous effect.
		ApplyWeakness(inst, target, data.multiplier, data.duration)
		FX.Refresh(inst)
	end
end

local function OnDetached(inst, target)
	Cleanup(inst, target)
	inst:Remove()
end

local function OnSave(inst, data)
	if inst._multiplier ~= nil then
		data.multiplier = inst._multiplier
		data.duration = math.max(0, inst._endtime - GetTime())
	end
end

local function OnLoad(inst, data)
	if data ~= nil and data.multiplier ~= nil and data.duration ~= nil then
		inst._loaded = { multiplier = data.multiplier, duration = data.duration }
	end
end

local function weaknessfn()
	local inst = CreateEntity()

	if not TheWorld.ismastersim then
		inst:DoTaskInTime(0, inst.Remove)
		return inst
	end

	inst.entity:AddTransform()
	inst.entity:Hide()
	inst.persists = false
	inst:AddTag("CLASSIFIED")

	inst._weakness = true -- Use the weakness visual from ms_blowdart_fx.

	inst:AddComponent("debuff")
	inst.components.debuff:SetAttachedFn(OnAttached)
	inst.components.debuff:SetDetachedFn(OnDetached)
	inst.components.debuff:SetExtendedFn(OnExtended)
	inst.components.debuff.keepondespawn = true

	inst.OnSave = OnSave
	inst.OnLoad = OnLoad
	inst:ListenForEvent("onremove", function(inst)
		Cleanup(inst, inst.components.debuff.target)
	end)

	return inst
end

local function MakeFood(def)
	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddNetwork()

		MakeInventoryPhysics(inst)

		inst.AnimState:SetBank("ms_bracket_fungus")
		inst.AnimState:SetBuild("ms_bracket_fungus")
		inst.AnimState:PlayAnimation(def.anim)
		inst.scrapbook_anim = def.anim

		inst:AddTag("food")
		if def.cooked ~= nil then
			-- No "mushroom" tag: the mushroom farm has no art for this fungus.
			inst:AddTag("cookable")
			inst.pickupsound = "vegetation_firm"
			MakeInventoryFloatable(inst, "small", 0.1, 0.88)
		else
			MakeInventoryFloatable(inst, "small", 0.05, 0.9)
		end

		inst.entity:SetPristine()
		if not TheWorld.ismastersim then
			return inst
		end

		inst:AddComponent("inspectable")
		inst:AddComponent("inventoryitem")
		inst.components.inventoryitem.atlasname = MS_ITEMS_ATLAS
		inst.components.inventoryitem.imagename = def.name

		inst:AddComponent("stackable")
		inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

		inst:AddComponent("tradable")

		inst:AddComponent("edible")
		inst.components.edible.healthvalue = 0
		inst.components.edible.hungervalue = 12.5
		inst.components.edible.sanityvalue = def.sanity
		inst.components.edible.foodtype = FOODTYPE.VEGGIE
		inst.components.edible:SetOnEatenFn(function(food, eater)
			if IsLiving(eater) then
				eater:AddDebuff(WEAKNESS, WEAKNESS, { multiplier = def.multiplier, duration = def.duration })
			end
		end)

		inst:AddComponent("perishable")
		inst.components.perishable:SetPerishTime(TUNING.PERISH_MED)
		inst.components.perishable:StartPerishing()
		inst.components.perishable.onperishreplacement = "spoiled_food"

		if def.cooked ~= nil then
			inst:AddComponent("cookable")
			inst.components.cookable.product = def.cooked
		else
			inst:AddComponent("fuel")
			inst.components.fuel.fuelvalue = TUNING.TINY_FUEL
		end

		MakeSmallBurnable(inst, TUNING.TINY_BURNTIME)
		MakeSmallPropagator(inst)
		MakeHauntableLaunchAndPerish(inst)

		return inst
	end

	local prefabs = { "spoiled_food", WEAKNESS }
	if def.cooked ~= nil then
		table.insert(prefabs, def.cooked)
	end

	return Prefab(def.name, fn, assets, prefabs)
end

return
	MakeFood({ name = "ms_bracket_fungus", anim = "idle", sanity = -15, multiplier = 0.7, duration = 120, cooked = "ms_bracket_fungus_cooked" }),
	MakeFood({ name = "ms_bracket_fungus_cooked", anim = "idle_cooked", sanity = -5, multiplier = 0.85, duration = 60 }),
	Prefab(WEAKNESS, weaknessfn, nil, { FX.WEAKNESS })
