local prefabs =
{
	"collapse_small",
}

local function _PlayAnimation(inst, anim, loop)
	inst.AnimState:PlayAnimation(anim, loop)
	if inst.back then
		inst.back.AnimState:PlayAnimation(anim, loop)
	end
end

local function _PushAnimation(inst, anim, loop)
	inst.AnimState:PushAnimation(anim, loop)
	if inst.back then
		inst.back.AnimState:PushAnimation(anim, loop)
	end
end

local function _AnimSetTime(inst, t)
	inst.AnimState:SetTime(t)
	if inst.back then
		inst.back.AnimState:SetTime(t)
	end
end

local function OnHit(inst, worker, workleft, numworks)
	if not inst:HasTag("burnt") then
		_PlayAnimation(inst, "hit")
		_PushAnimation(inst, "idle", false)
		inst.components.sittable:EjectOccupier()
	end
end

local function OnHammered(inst, worker)
	local collapse_fx = SpawnPrefab("collapse_small")
	collapse_fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
	collapse_fx:SetMaterial(inst._burnable and "wood" or "stone")

	inst.components.lootdropper:DropLoot()

	inst:Remove()
end

local function OnBuilt(inst, data)
	_PlayAnimation(inst, "place")
	_PushAnimation(inst, "idle", false)

	inst.SoundEmitter:PlaySound("dontstarve/common/repair_stonefurniture")

	local builder = (data and data.builder) or nil
	TheWorld:PushEvent("CHEVO_makechair", {target = inst, doer = builder})
end

local function GetStatus(inst)
	return (inst:HasTag("burnt") and "BURNT") or
		(inst.components.sittable:IsOccupied() and "OCCUPIED") or
		nil
end

local assets =
{
  Asset("ANIM", "anim/bone_chair.zip"),
  Asset("ANIM", "anim/wood_chair.zip")
}
	
local function OnBackReplicated(inst)
  local parent = inst.entity:GetParent()
  if parent ~= nil and (parent.prefab == inst.prefab:sub(1, -6)) then
    parent.highlightchildren = { inst }
  end
end

local function backfn()
  local inst = CreateEntity()

  inst.entity:AddTransform()
  inst.entity:AddAnimState()
  inst.entity:AddNetwork()

  inst.Transform:SetFourFaced()
  
  inst:AddTag("FX")

  inst.AnimState:SetBank("wood_chair")
  inst.AnimState:SetBuild("bone_chair")
  inst.AnimState:PlayAnimation("idle")
  inst.AnimState:SetFinalOffset(3)
  inst.AnimState:Hide("parts")

  inst.entity:SetPristine()

  if not TheWorld.ismastersim then
    inst.OnEntityReplicated = OnBackReplicated

    return inst
  end

  inst.persists = false

  return inst
end

local function fn()
  local inst = CreateEntity()

  inst.entity:AddTransform()
  inst.entity:AddAnimState()
  inst.entity:AddSoundEmitter()
  inst.entity:AddNetwork()

  inst:SetDeploySmartRadius(0.875) --recipe min_spacing/2

  MakeObstaclePhysics(inst, 0.25)

  inst.Transform:SetFourFaced()

  inst:AddTag("structure")
  inst:AddTag("faced_chair")
  inst:AddTag("rotatableobject")

  inst.AnimState:SetBank("wood_chair")
  inst.AnimState:SetBuild("bone_chair")
  inst.AnimState:PlayAnimation("idle")
  inst.AnimState:SetFinalOffset(-1)
  inst.AnimState:Hide("back_over")

  inst.entity:SetPristine()

  if not TheWorld.ismastersim then
    return inst
  end


 
  inst.back = SpawnPrefab("ms_bone_chair_back")
  inst.back.entity:SetParent(inst.entity)
  inst.highlightchildren = { inst.back }

  inst:AddComponent("inspectable")
  inst.components.inspectable.getstatus = GetStatus

  inst:AddComponent("lootdropper")

  inst:AddComponent("sittable")

  inst:AddComponent("savedrotation")
  inst.components.savedrotation.dodelayedpostpassapply = true

  inst:AddComponent("workable")
  inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
  inst.components.workable:SetWorkLeft(1)
  inst.components.workable:SetOnWorkCallback(OnHit)
  inst.components.workable:SetOnFinishCallback(OnHammered)

  inst:ListenForEvent("onbuilt", OnBuilt)

  AddSelfToFurnitureWatcher(inst)
  MakeHauntableWork(inst)

  return inst
end

return Prefab("ms_bone_chair", fn, assets, prefabs),
Prefab("ms_bone_chair_back", backfn, assets, prefabs),
MakePlacer("ms_bone_chair_placer", "wood_chair", "bone_chair", "idle", nil, nil, nil, nil, 15, "four")
