-- Bracket fungus tree, based on the vanilla small mushtree.

local BUILD = "ms_bracket_fungus_tree"
local BURNT_FX = "ms_bracket_fungus_tree_burntfx"

local assets =
{
	Asset("ANIM", "anim/ms_bracket_fungus_tree.zip"),
}

local prefabs =
{
	"log",
	"ms_bracket_fungus",
	"charcoal",
	"ash",
	BURNT_FX,
}

local function tree_burnt(inst)
	inst.components.lootdropper:SpawnLootPrefab("ash")
	if math.random() < 0.5 then
		inst.components.lootdropper:SpawnLootPrefab("charcoal")
	end
	SpawnPrefab(BURNT_FX).Transform:SetPosition(inst.Transform:GetWorldPosition())
	inst:Remove()
end

local function stump_burnt(inst)
	SpawnPrefab("ash").Transform:SetPosition(inst.Transform:GetWorldPosition())
	inst:Remove()
end

local function dig_up_stump(inst)
	inst.components.lootdropper:SpawnLootPrefab("log")
	inst:Remove()
end

local function inspect_tree(inst)
	return inst:HasTag("stump") and "CHOPPED" or nil
end

local function CancelGrowth(inst)
	if inst._growtask ~= nil then
		inst._growtask:Cancel()
		inst._growtask = nil
	end
end

local function DoGrowNextStage(inst)
	inst._growtask = nil
	if not inst:HasTag("stump") then
		inst.components.growable:SetStage(inst.components.growable:GetNextStage())
	end
end

local function MakeStage(name, index, scale, anim, sound)
	return
	{
		name = name,
		time = function(inst)
			return GetRandomWithVariance(
				TUNING.EVERGREEN_GROW_TIME[index].base,
				TUNING.EVERGREEN_GROW_TIME[index].random
			)
		end,
		fn = function(inst)
			inst.Transform:SetScale(scale, scale, scale)
		end,
		growfn = function(inst)
			inst.AnimState:PlayAnimation(anim)
			inst.AnimState:PushAnimation("idle_loop", true)
			inst.SoundEmitter:PlaySound(sound)
			CancelGrowth(inst)
			inst._growtask = inst:DoTaskInTime(14 * FRAMES, DoGrowNextStage)
		end,
	}
end

local growth_stages =
{
	MakeStage("short", 1, .9, "shrink", "dontstarve/cave/mushtree_tall_shrink"),
	MakeStage("normal", 2, 1, "change", "dontstarve/cave/mushtree_tall_grow_1"),
	MakeStage("tall", 3, 1.1, "change", "dontstarve/cave/mushtree_tall_grow_2"),
}

local function CustomOnHaunt(inst)
	if not inst:HasTag("stump") and math.random() < TUNING.HAUNT_CHANCE_HALF then
		inst.components.growable:DoGrowth()
		return true
	end
	return false
end

local function makestump(inst)
	if inst:HasTag("stump") then
		return
	end

	CancelGrowth(inst)
	RemovePhysicsColliders(inst)
	inst:AddTag("stump")
	inst:RemoveTag("shelter")

	inst:RemoveComponent("propagator")
	inst:RemoveComponent("burnable")
	MakeSmallPropagator(inst)
	MakeSmallBurnable(inst)
	inst.components.burnable:SetOnBurntFn(stump_burnt)

	inst.components.growable:StopGrowing()
	inst.components.growable.magicgrowable = false

	inst.components.lootdropper:SetLoot({})

	inst.components.workable:SetWorkAction(ACTIONS.DIG)
	inst.components.workable:SetOnWorkCallback(nil)
	inst.components.workable:SetOnFinishCallback(dig_up_stump)
	inst.components.workable:SetWorkLeft(1)

	inst.AnimState:PlayAnimation("idle_stump")
end

local function workcallback(inst, worker, workleft)
	if not (worker ~= nil and worker:HasTag("playerghost")) then
		inst.SoundEmitter:PlaySound("dontstarve/wilson/use_axe_mushroom")
	end
	if workleft > 0 then
		inst.AnimState:PlayAnimation("chop")
		inst.AnimState:PushAnimation("idle_loop", true)
	end
end

local function workfinishcallback(inst)
	inst.components.lootdropper:DropLoot(inst:GetPosition())
	makestump(inst)
	inst.SoundEmitter:PlaySound("dontstarve/forest/treefall")

	inst.AnimState:PlayAnimation("fall")
	inst.AnimState:PushAnimation("idle_stump")
end

local function onsave(inst, data)
	data.burnt = (inst.components.burnable ~= nil and inst.components.burnable:IsBurning()) or nil
	data.stump = inst:HasTag("stump") or nil
end

local function onload(inst, data)
	if data ~= nil then
		if data.burnt then
			if data.stump then
				stump_burnt(inst)
			else
				tree_burnt(inst)
			end
		elseif data.stump then
			makestump(inst)
		end
	end
end

local function fn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddAnimState()
	inst.entity:AddSoundEmitter()
	inst.entity:AddMiniMapEntity()
	inst.entity:AddNetwork()

	MakeObstaclePhysics(inst, .25)

	inst.AnimState:SetBank(BUILD)
	inst.AnimState:SetBuild(BUILD)
	inst.AnimState:PlayAnimation("idle_loop", true)
	inst.scrapbook_anim = "idle_loop"

	inst.MiniMapEntity:SetIcon("ms_bracket_fungus_tree.tex")
	inst.MiniMapEntity:SetPriority(-1)

	inst:AddTag("shelter")
	inst:AddTag("plant")
	inst:AddTag("tree")

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	local color = .7 + math.random() * .3
	inst.AnimState:SetMultColour(color, color, color, 1)
	inst.AnimState:SetFrame(math.random(inst.AnimState:GetCurrentAnimationNumFrames()) - 1)

	MakeMediumPropagator(inst)
	local burnable = MakeLargeBurnable(inst)
	burnable:SetFXLevel(5)
	burnable:SetOnBurntFn(tree_burnt)

	local growable = inst:AddComponent("growable")
	growable.stages = growth_stages
	growable:SetStage(math.random(#growth_stages))
	growable.loopstages = true
	growable.growonly = true
	growable.magicgrowable = true
	growable:StartGrowing()

	inst:AddComponent("simplemagicgrower")
	inst.components.simplemagicgrower:SetLastStage(#growth_stages - 1)

	inst:AddComponent("inspectable")
	inst.components.inspectable.getstatus = inspect_tree

	inst:AddComponent("lootdropper")
	inst.components.lootdropper:SetLoot({ "log", "ms_bracket_fungus" })

	local workable = inst:AddComponent("workable")
	workable:SetWorkAction(ACTIONS.CHOP)
	workable:SetWorkLeft(TUNING.MUSHTREE_CHOPS_SMALL)
	workable:SetOnWorkCallback(workcallback)
	workable:SetOnFinishCallback(workfinishcallback)

	MakeHauntableIgnite(inst)
	AddHauntableCustomReaction(inst, CustomOnHaunt)

	inst.OnSave = onsave
	inst.OnLoad = onload

	return inst
end

local function burntfxfn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddAnimState()
	inst.entity:AddSoundEmitter()
	inst.entity:AddNetwork()

	inst.AnimState:SetBank(BUILD)
	inst.AnimState:SetBuild(BUILD)
	inst.AnimState:PlayAnimation("chop_burnt")

	inst.SoundEmitter:PlaySound("dontstarve/forest/treeCrumble")

	inst:AddTag("FX")

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	inst.persists = false
	inst:ListenForEvent("animover", inst.Remove)
	-- In case the entity is off screen and the animation is asleep.
	inst:DoTaskInTime(inst.AnimState:GetCurrentAnimationLength() + FRAMES, inst.Remove)

	return inst
end

return Prefab("ms_bracket_fungus_tree", fn, assets, prefabs),
	Prefab(BURNT_FX, burntfxfn, assets)
