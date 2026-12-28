-- Mountain blow darts: knockback, poison, and weakening.

local Common = require("ms_blowdart_common")
local FX = require("ms_blowdart_fx")

local assets =
{
	Asset("ANIM", "anim/ms_blow_dart.zip"),
	Asset("ANIM", "anim/swap_blowdart_pipe.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

local prefabs =
{
	"impact",
	Common.POISON,
	Common.WEAKNESS,
	FX.POISON,
	FX.WEAKNESS,
}

local function IsLivingTarget(target)
	return target ~= nil and target:IsValid()
		and target.components.health ~= nil
		and not IsEntityDeadOrGhost(target)
end

local function Cleanup(inst, target)
	FX.Stop(inst)
	if inst._task ~= nil then
		inst._task:Cancel()
		inst._task = nil
	end
	if target ~= nil and target:IsValid() and inst._weakness then
		if target.components.locomotor ~= nil then
			target.components.locomotor:RemoveExternalSpeedMultiplier(inst, Common.WEAKNESS)
		end
		target:RemoveTag(Common.WEAKNESS)
	end
end

local function OnDetached(inst, target)
	Cleanup(inst, target)
	inst:Remove()
end

local function StopDebuff(inst)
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

local function PoisonTick(inst)
	inst._task = nil
	local target = inst.components.debuff.target
	if not IsLivingTarget(target) then
		StopDebuff(inst)
		return
	end

	inst._remaining = inst._remaining - 1
	local attacker = inst._attacker
	if attacker ~= nil and not attacker:IsValid() then
		attacker = nil
		inst._attacker = nil
	end

	-- Schedule before dealing damage, because damage callbacks may remove or refresh the debuff.
	if inst._remaining > 0 then
		Schedule(inst, 1)
	end

	local health = target.components.health
	health:DoDelta(-Common.POISON_DAMAGE, true, Common.POISON, false, attacker, true)

	if target:IsValid() and health:IsDead() and attacker ~= nil and attacker:IsValid() then
		attacker:PushEvent("killed", { victim = target, attacker = attacker })
	end

	if inst:IsValid() and inst.components.debuff.target ~= nil
		and inst._remaining <= 0 then
		StopDebuff(inst)
	end
end

local function WeaknessDone(inst)
	inst._task = nil
	StopDebuff(inst)
end

local function ResetDuration(inst)
	inst._remaining = inst._weakness and 1 or Common.POISON_DURATION
	inst._endtime = GetTime() + (inst._weakness and Common.WEAKNESS_DURATION or Common.POISON_DURATION)
	Schedule(inst, inst._weakness and Common.WEAKNESS_DURATION or 1)
end

local function OnAttached(inst, target, followsymbol, followoffset, data)
	inst.entity:SetParent(target.entity)
	inst.Transform:SetPosition(0, 0, 0)

	local function stop()
		StopDebuff(inst)
	end
	inst:ListenForEvent("death", stop, target)
	inst:ListenForEvent("onremove", stop, target)

	if not IsLivingTarget(target) then
		inst:DoTaskInTime(0, StopDebuff)
		return
	end

	if data ~= nil then
		inst._attacker = data.attacker
	end

	if inst._weakness then
		target:AddTag(Common.WEAKNESS)
		if target.components.locomotor ~= nil then
			target.components.locomotor:SetExternalSpeedMultiplier(inst, Common.WEAKNESS, Common.WEAKNESS_MULTIPLIER)
		end
	end

	if inst._loaded_delay ~= nil then
		local delay = math.max(0, inst._loaded_delay)
		inst._endtime = GetTime() + delay + (inst._weakness and 0 or math.max(0, inst._remaining - 1))
		Schedule(inst, delay)
		inst._loaded_delay = nil
	else
		ResetDuration(inst)
	end
	FX.Start(inst, target)
end

local function OnExtended(inst, target, followsymbol, followoffset, data)
	if data ~= nil then
		inst._attacker = data.attacker
	end
	ResetDuration(inst)
	FX.Refresh(inst)
end

local function OnSave(inst, data)
	data.remaining = inst._remaining
	data.delay = inst._nexttime ~= nil and math.max(0, inst._nexttime - GetTime()) or nil
end

local function OnLoad(inst, data)
	if data ~= nil and data.remaining ~= nil and data.delay ~= nil then
		inst._remaining = data.remaining
		inst._loaded_delay = data.delay
	end
end

local function MakeDebuff(name, weakness)
	local function fn()
		local inst = CreateEntity()

		if not TheWorld.ismastersim then
			inst:DoTaskInTime(0, inst.Remove)
			return inst
		end

		inst.entity:AddTransform()
		inst.entity:Hide()
		inst.persists = false
		inst:AddTag("CLASSIFIED")

		inst._weakness = weakness
		inst._tick = weakness and WeaknessDone or PoisonTick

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
	return Prefab(name, fn, nil, { weakness and FX.WEAKNESS or FX.POISON })
end

local function ApplyDebuff(inst, attacker, target, name)
	if IsLivingTarget(target) and not target:HasAnyTag("structure", "wall") then
		-- Bosses receive the same effects as other creatures.
		target:AddDebuff(name, name, { attacker = attacker })
	end
end

local function GreyAttack(inst, attacker, target)
	if not IsLivingTarget(target) or target.sg == nil then
		return
	end
	local sg = target.sg
	if not (sg:HasState("knockback") or sg:HasState("knockbacklanded")) then
		return
	end
	if attacker == nil or not attacker:IsValid() then
		return
	end

	local data = { knocker = attacker, radius = 20, strengthmult = 1 }
	if target:HasTag("epic") and sg.mem.noknockback then
		-- Process the preceding hit first, then override the boss's knockback immunity.
		sg:HandleEvents()
		if IsLivingTarget(target) and target.sg == sg then
			sg.mem.noknockback = nil
			local ok, err = pcall(target.PushEventImmediate, target, "knockback", data)
			sg.mem.noknockback = true
			if not ok then
				error(err)
			end
		end
	else
		target:PushEvent("knockback", data)
	end
end

local function GreenAttack(inst, attacker, target)
	ApplyDebuff(inst, attacker, target, Common.POISON)
end

local function BrownAttack(inst, attacker, target)
	ApplyDebuff(inst, attacker, target, Common.WEAKNESS)
end

local DARTS =
{
	green = { damage = 60, onattack = GreenAttack },
	grey = { damage = 60, onattack = GreyAttack },
	brown = { damage = 0, onattack = BrownAttack },
}

local function onequip(inst, owner)
	owner.AnimState:OverrideSymbol("swap_object", "swap_blowdart_pipe", "swap_blowdart_pipe")
	owner.AnimState:Show("ARM_carry")
	owner.AnimState:Hide("ARM_normal")
end

local function onunequip(inst, owner)
	owner.AnimState:ClearOverrideSymbol("swap_object")
	owner.AnimState:Hide("ARM_carry")
	owner.AnimState:Show("ARM_normal")
end

local function onhit(inst, attacker, target)
	local impactfx = SpawnPrefab("impact")
	if impactfx ~= nil and target.components.combat ~= nil then
		local follower = impactfx.entity:AddFollower()
		follower:FollowSymbol(target.GUID, target.components.combat.hiteffectsymbol, 0, 0, 0)
		if attacker ~= nil and attacker:IsValid() then
			impactfx:FacePoint(attacker.Transform:GetWorldPosition())
		end
	end
	inst:Remove()
end

local function onthrown(inst)
	inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
	inst.components.inventoryitem.pushlandedevents = false
end

local function MakeBlowDart(name, colour)
	local idle = "idle_ms_" .. colour
	local dart = "dart_ms_" .. colour

	local function onthrownanim(inst)
		inst.AnimState:PlayAnimation(dart)
		inst:AddTag("NOCLICK")
		inst.persists = false
	end

	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddNetwork()

		MakeInventoryPhysics(inst)

		inst.AnimState:SetBank("ms_blow_dart")
		inst.AnimState:SetBuild("ms_blow_dart")
		inst.AnimState:PlayAnimation(idle)
		inst.scrapbook_anim = idle

		inst:AddTag("blowdart")
		inst:AddTag("sharp")
		inst:AddTag("weapon")
		inst:AddTag("projectile")

		MakeInventoryFloatable(inst, "small", 0.05, { 0.75, 0.5, 0.75 })

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		inst:AddComponent("weapon")
		inst.components.weapon:SetDamage(DARTS[colour].damage)
		inst.components.weapon:SetOnAttack(DARTS[colour].onattack)
		inst.components.weapon:SetRange(8, 10)

		inst:AddComponent("projectile")
		inst.components.projectile:SetSpeed(60)
		inst.components.projectile:SetOnHitFn(onhit)
		inst.components.projectile:SetOnMissFn(inst.Remove)
		inst.components.projectile:SetOnThrownFn(onthrownanim)
		inst:ListenForEvent("onthrown", onthrown)

		inst:AddComponent("inspectable")

		inst:AddComponent("inventoryitem")
		inst.components.inventoryitem.atlasname = MS_ITEMS_ATLAS
		inst.components.inventoryitem.imagename = name

		inst:AddComponent("stackable")

		inst:AddComponent("equippable")
		inst.components.equippable:SetOnEquip(onequip)
		inst.components.equippable:SetOnUnequip(onunequip)
		inst.components.equippable.equipstack = true

		inst.components.floater:SetBankSwapOnFloat(true, -4, {
			sym_build = "ms_blow_dart",
			bank = "ms_blow_dart",
			anim = idle,
		})

		MakeHauntableLaunch(inst)

		return inst
	end

	return Prefab(name, fn, assets, prefabs)
end

return MakeBlowDart("ms_blowdart_green", "green"),
	MakeBlowDart("ms_blowdart_grey", "grey"),
	MakeBlowDart("ms_blowdart_brown", "brown"),
	MakeDebuff(Common.POISON, false),
	MakeDebuff(Common.WEAKNESS, true),
	FX.Prefabs()
