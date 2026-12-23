local assets =
{
	Asset("ANIM", "anim/ms_eggs.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

-- Placeholder icon. Replace with an own "ms_stone_egg" entry in the
-- mountain_items atlas (and register it in init_assets.lua) when the art exists.
local PLACEHOLDER_ICON = "ms_geode_ore"

local function MakeEgg(name, symbol)
	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddSoundEmitter()
		inst.entity:AddNetwork()

		MakeInventoryPhysics(inst)

		inst.AnimState:SetBank("ms_eggs")
		inst.AnimState:SetBuild("ms_eggs")
		inst.AnimState:PlayAnimation("idle")

		inst.pickupsound = "rock"

		MakeInventoryFloatable(inst, "small", 0.1, 0.8)

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		inst:AddComponent("stackable")
		inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

		inst:AddComponent("inspectable")

		inst:AddComponent("inventoryitem")
		inst.components.inventoryitem.atlasname = MS_ITEMS_ATLAS
		inst.components.inventoryitem.imagename = PLACEHOLDER_ICON

		inst:AddComponent("tradable")

		MakeHauntableLaunch(inst)

		return inst
	end

	return Prefab(name, fn, assets)
end

return MakeEgg("ms_stone_egg", "stone_egg")
