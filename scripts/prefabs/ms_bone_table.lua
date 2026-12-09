local function GetStatus(inst)
	return (inst:HasTag("burnt") and "BURNT") or
		(inst:HasTag("hasfurnituredecoritem") and "HAS_ITEM") or
		nil
end

--
local function AbleToAcceptDecor(inst, item, giver)
    return (item ~= nil)
end

local function OnDecorGiven(inst, item, giver)
    if not item then return end

    inst.SoundEmitter:PlaySound("wintersfeast2019/winters_feast/table/food")

    if item.Physics then item.Physics:SetActive(false) end
    if item.Follower then item.Follower:FollowSymbol(inst.GUID, "swap_object") end
end

local function OnDecorTaken(inst, item)
    -- Item might be nil if it's taken in a way that destroys it.
    if item then
        if item.Physics then item.Physics:SetActive(true) end
        if item.Follower then item.Follower:StopFollowing() end
    end
end

--
local function TossDecorItem(inst)
    local item = inst.components.furnituredecortaker:TakeItem()
    if item then
        inst.components.lootdropper:FlingItem(item)
    end
end

local function OnHammer(inst, worker, workleft, workcount)
    inst.AnimState:PlayAnimation("hit")
    inst.AnimState:PushAnimation("idle")
end

local function OnHammered(inst, worker)
    local collapse_fx = SpawnPrefab("collapse_small")
    collapse_fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    collapse_fx:SetMaterial(inst._burnable and "wood" or "stone")

    inst.components.lootdropper:DropLoot()

    TossDecorItem(inst)

    inst:Remove()
end

--
local function OnBuilt(inst)
    inst.AnimState:PlayAnimation("place")
    inst.AnimState:PushAnimation("idle", false)

    inst.SoundEmitter:PlaySound("dontstarve/common/repair_stonefurniture")
end
--
local assets =
  {
    Asset("ANIM", "anim/wood_table.zip"),
    Asset("ANIM", "anim/bone_table_square.zip"),
  }

  local prefabs =
  {
      "collapse_small",
  }

  local function fn()
    
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()

    inst:SetDeploySmartRadius(0.875) --recipe min_spacing/2

    MakeObstaclePhysics(inst, 0.7)

    inst.AnimState:SetBank("wood_table")
    inst.AnimState:SetBuild("bone_table_square")
    inst.AnimState:PlayAnimation("idle")
    inst.AnimState:SetFinalOffset(-1)

    inst.Transform:SetTwoFaced()
    
    inst:AddTag("decortable")
    inst:AddTag("structure")

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    local furnituredecortaker = inst:AddComponent("furnituredecortaker")
    furnituredecortaker.abletoaccepttest = AbleToAcceptDecor
    furnituredecortaker.ondecorgiven = OnDecorGiven
    furnituredecortaker.ondecortaken = OnDecorTaken

    --
    local inspectable = inst:AddComponent("inspectable")
    inspectable.getstatus = GetStatus

    inst:AddComponent("lootdropper")

    --
    local savedrotation = inst:AddComponent("savedrotation")
    savedrotation.dodelayedpostpassapply = true

    --
    local workable = inst:AddComponent("workable")
    workable:SetWorkAction(ACTIONS.HAMMER)
    workable:SetWorkLeft(5)
    workable:SetOnWorkCallback(OnHammer)
    workable:SetOnFinishCallback(OnHammered)

    MakeHauntableWork(inst)

    inst:ListenForEvent("ondeconstructstructure", TossDecorItem)
    inst:ListenForEvent("onbuilt", OnBuilt)

    return inst
  end
    
return Prefab("ms_bone_table", fn, assets, prefabs),
  MakePlacer("ms_bone_table_placer", "wood_table", "bone_table_square", "idle")