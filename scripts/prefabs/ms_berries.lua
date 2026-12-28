local FX = require("ms_blowdart_fx")

local POISON = "ms_whiteberry_poison"
local POISON_DAMAGE = 2

local assets =
{
	Asset("ANIM", "anim/ms_berries.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

local function IsLiving(target)
	return target ~= nil and target:IsValid()
		and target.components.health ~= nil
		and not IsEntityDeadOrGhost(target)
end

local function StopPoison(inst)
	if inst:IsValid() and inst.components.debuff.target ~= nil then
		inst.components.debuff:Stop()
	end
end

local function Schedule(inst, delay)
	if inst._task ~= nil then
		inst._task:Cancel()
	end
	inst._nexttime = GetTime() + delay
	inst._task = inst:DoTaskInTime(delay, inst._tick)
end

local function StartActivePoison(inst)
	inst._active = true
	local target = inst.components.debuff.target
	inst._endtime = GetTime() + inst._remaining
	FX.Start(inst, target)
	Schedule(inst, 1)
end

local function PoisonTick(inst)
	inst._task = nil
	local target = inst.components.debuff.target
	if not IsLiving(target) then
		StopPoison(inst)
		return
	end

	if not inst._active then
		StartActivePoison(inst)
		return
	end

	inst._remaining = inst._remaining - 1
	if inst._remaining > 0 then
		Schedule(inst, 1)
	end

	target.components.health:DoDelta(-POISON_DAMAGE, true, POISON, false, nil, true)

	if inst:IsValid() and inst.components.debuff.target ~= nil and inst._remaining <= 0 then
		StopPoison(inst)
	end
end

local function ResetPoison(inst, data)
	FX.Stop(inst)
	inst._active = false
	inst._remaining = data.duration
	inst._endtime = nil
	Schedule(inst, data.delay)
end

local function Cleanup(inst)
	FX.Stop(inst)
	if inst._task ~= nil then
		inst._task:Cancel()
		inst._task = nil
	end
end

local function OnAttached(inst, target, followsymbol, followoffset, data)
	inst.entity:SetParent(target.entity)
	inst.Transform:SetPosition(0, 0, 0)

	local function stop()
		StopPoison(inst)
	end
	inst:ListenForEvent("death", stop, target)
	inst:ListenForEvent("onremove", stop, target)

	if not IsLiving(target) then
		inst:DoTaskInTime(0, StopPoison)
		return
	end

	if data ~= nil then
		ResetPoison(inst, data)
	elseif inst._loaded_delay ~= nil then
		local delay = math.max(0, inst._loaded_delay)
		inst._loaded_delay = nil
		if inst._active then
			inst._endtime = GetTime() + delay + math.max(0, inst._remaining - 1)
			FX.Start(inst, target)
		end
		Schedule(inst, delay)
	else
		inst:DoTaskInTime(0, StopPoison)
	end
end

local function OnExtended(inst, target, followsymbol, followoffset, data)
	if data ~= nil then
		ResetPoison(inst, data)
	end
end

local function OnDetached(inst, target)
	Cleanup(inst)
	inst:Remove()
end

local function OnSave(inst, data)
	data.active = inst._active
	data.remaining = inst._remaining
	data.delay = inst._nexttime ~= nil and math.max(0, inst._nexttime - GetTime()) or nil
end

local function OnLoad(inst, data)
	if data ~= nil and data.remaining ~= nil and data.delay ~= nil then
		inst._active = data.active == true
		inst._remaining = data.remaining
		inst._loaded_delay = data.delay
	end
end

local function poisonfn()
	local inst = CreateEntity()

	if not TheWorld.ismastersim then
		inst:DoTaskInTime(0, inst.Remove)
		return inst
	end

	inst.entity:AddTransform()
	inst.entity:Hide()
	inst.persists = false
	inst:AddTag("CLASSIFIED")

	inst._tick = PoisonTick
	inst:AddComponent("debuff")
	inst.components.debuff:SetAttachedFn(OnAttached)
	inst.components.debuff:SetDetachedFn(OnDetached)
	inst.components.debuff:SetExtendedFn(OnExtended)
	inst.components.debuff.keepondespawn = true

	inst.OnSave = OnSave
	inst.OnLoad = OnLoad
	inst:ListenForEvent("onremove", Cleanup)

	return inst
end

local function MakeFood(def)
	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddNetwork()

		MakeInventoryPhysics(inst)

		inst.AnimState:SetBank("ms_berries")
		inst.AnimState:SetBuild("ms_berries")
		inst.AnimState:PlayAnimation(def.anim)

		inst:AddTag("food")
		if def.cooked ~= nil then
			inst:AddTag("cookable")
		end

		MakeInventoryFloatable(inst, "med", nil, 0.7)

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
		inst:AddComponent("bait")

		inst:AddComponent("edible")
		inst.components.edible.healthvalue = def.health
		inst.components.edible.hungervalue = 12.5
		inst.components.edible.sanityvalue = 0
		inst.components.edible.foodtype = FOODTYPE.VEGGIE
		inst.components.edible.secondaryfoodtype = FOODTYPE.BERRY

		if def.delay ~= nil then
			inst.components.edible:SetOnEatenFn(function(food, eater)
				if IsLiving(eater) then
					eater:AddDebuff(POISON, POISON, { delay = def.delay, duration = def.duration })
				end
			end)
		end

		inst:AddComponent("perishable")
		inst.components.perishable:SetPerishTime(def.cooked ~= nil and TUNING.PERISH_FAST or TUNING.PERISH_SUPERFAST)
		inst.components.perishable:StartPerishing()
		inst.components.perishable.onperishreplacement = "spoiled_food"

		if def.cooked ~= nil then
			inst:AddComponent("cookable")
			inst.components.cookable.product = def.cooked
		end

		MakeSmallBurnable(inst)
		MakeSmallPropagator(inst)
		MakeHauntableLaunchAndPerish(inst)

		return inst
	end

	local prefabs = { "spoiled_food" }
	if def.cooked ~= nil then
		table.insert(prefabs, def.cooked)
	end
	if def.delay ~= nil then
		table.insert(prefabs, POISON)
	end

	return Prefab(def.name, fn, assets, prefabs)
end

return
	MakeFood({ name = "ms_whiteberry", anim = "whiteberry", health = 0, cooked = "ms_whiteberry_cooked", delay = 60, duration = 30 }),
	MakeFood({ name = "ms_whiteberry_cooked", anim = "whiteberry_cooked", health = 0, delay = 120, duration = 40 }),
	MakeFood({ name = "ms_raspberry", anim = "raspberry", health = 12.5, cooked = "ms_raspberry_cooked" }),
	MakeFood({ name = "ms_raspberry_cooked", anim = "raspberry_cooked", health = 20 }),
	Prefab(POISON, poisonfn, nil, { FX.POISON })
