local assets =
{
	Asset("ANIM", "anim/ms_eggs.zip"),
	Asset("ATLAS", "images/inventoryimages/mountain_items.xml"),
	Asset("IMAGE", "images/inventoryimages/mountain_items.tex"),
}

local prefabs =
{
	"bird_egg",
	"flint",
	"rocks",
	"mountain_suspicious_ore",
	"rock_break_fx",
}

-- Placeholder icon. Replace with an own "ms_stone_egg" entry in the
-- mountain_items atlas (and register it in init_assets.lua) when the art exists.
local PLACEHOLDER_ICON = "ms_geode_ore"

local WORK_LEFT = 1

local function GetBonusLoot()
	local roll = math.random()
	if roll < 0.5 then
		return "flint"
	elseif roll < 0.75 then
		return "rocks"
	end
	return "mountain_suspicious_ore"
end

local function DropCrackedLoot(inst, worker)
	local pt = inst:GetPosition()
	SpawnPrefab("rock_break_fx").Transform:SetPosition(pt:Get())

	local egg = SpawnPrefab("bird_egg")
	LaunchAt(egg, inst, worker, 0.5, 1, nil, 0)

	local bonus = SpawnPrefab(GetBonusLoot())
	LaunchAt(bonus, inst, worker, 0.5, 1, nil, 0)
end

local function OnWork(inst, worker, workleft, workdone)
	local num_opened = math.clamp(math.ceil(workdone / WORK_LEFT), 1, inst.components.stackable:StackSize())

	for _ = 1, num_opened do
		DropCrackedLoot(inst, worker)
	end

	local top = inst.components.stackable:Get(num_opened)
	top:Remove()
end

local function OnStackSizeChanged(inst, data)
	if data ~= nil and data.stacksize ~= nil and inst.components.workable ~= nil then
		inst.components.workable:SetWorkLeft(data.stacksize * WORK_LEFT)
	end
end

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

		inst:AddComponent("workable")
		inst.components.workable:SetWorkAction(ACTIONS.MINE)
		inst.components.workable:SetWorkLeft(WORK_LEFT * inst.components.stackable.stacksize)
		inst.components.workable:SetOnWorkCallback(OnWork)

		inst:ListenForEvent("stacksizechange", OnStackSizeChanged)

		MakeHauntableLaunch(inst)

		return inst
	end

	return Prefab(name, fn, assets, prefabs)
end

return MakeEgg("ms_stone_egg", "stone_egg")
