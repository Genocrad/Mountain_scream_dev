local assets =
{
	Asset("ANIM", "anim/ms_feathers.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

local function MakeFeather(name, symbol)
	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddNetwork()

		MakeInventoryPhysics(inst)

		inst.AnimState:SetBank("ms_feathers")
		inst.AnimState:SetBuild("ms_feathers")
		inst.AnimState:PlayAnimation("idle")
		if symbol ~= "feather_brown" then
			inst.AnimState:OverrideSymbol("feather_brown", "ms_feathers", symbol)
		end

		inst.pickupsound = "cloth"

		inst:AddTag("cattoy")
		inst:AddTag("birdfeather")

		MakeInventoryFloatable(inst, "small", 0.05, 0.95)

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		inst:AddComponent("stackable")
		inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

		inst:AddComponent("inspectable")

		MakeSmallBurnable(inst, TUNING.SMALL_BURNTIME)
		MakeSmallPropagator(inst)

		inst:AddComponent("fuel")
		inst.components.fuel.fuelvalue = TUNING.TINY_FUEL

		MakeHauntableLaunchAndIgnite(inst)

		inst:AddComponent("inventoryitem")
		inst.components.inventoryitem.nobounce = true
		inst.components.inventoryitem.atlasname = MS_ITEMS_ATLAS
		inst.components.inventoryitem.imagename = name

		inst:AddComponent("tradable")
		inst:AddComponent("snowmandecor")

		return inst
	end

	return Prefab(name, fn, assets)
end

return MakeFeather("ms_feather_green", "feather_green"),
	MakeFeather("ms_feather_grey", "feather_grey"),
	MakeFeather("ms_feather_brown", "feather_brown")
