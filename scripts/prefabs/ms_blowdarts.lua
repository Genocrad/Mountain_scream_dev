-- Mountain blow darts. Same handling as the vanilla pipe dart, without the
-- sleep / fire / electric effects.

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
		inst.components.weapon:SetDamage(TUNING.PIPE_DART_DAMAGE)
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
	MakeBlowDart("ms_blowdart_brown", "brown")
