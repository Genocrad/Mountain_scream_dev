local assets =
{
    Asset("ANIM", "anim/screamer_totem.zip"),
}

local function OnIgnite(inst)
  inst.AnimState:PlayAnimation("activate", true)
  if TheWorld.components.mountainscreamerspawner then
    TheWorld.components.mountainscreamerspawner:SpawnBossEncounter(inst) 
  end
  inst:DoTaskInTime(1, function() 
    ErodeAway(inst) 
  end)
end

local function OnExtinguish(inst)
  inst.AnimState:PlayAnimation("idle", true)
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("screamer_totem")
    inst.AnimState:SetBuild("screamer_totem")
    inst.AnimState:PlayAnimation("idle", true)

    inst.pickupsound = "rock"

	--waterproofer (from waterproofer component) added to pristine state for optimization
    inst:AddTag("waterproofer")

    MakeInventoryFloatable(inst, "med", 0.03, 0.65)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    -- Not standart function as it needs time. Boooooo
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(2)
    burnable:SetBurnTime(nil)
    burnable:AddBurnFX("torchfire", Vector3(0, 0, 0), "skull")
    burnable:SetOnIgniteFn(OnIgnite)
    burnable:SetOnExtinguishFn(OnExtinguish)

    ---------------------

    inst:AddComponent("inspectable")

    inst:AddComponent("inventoryitem")


    return inst
end

return Prefab("screamer_totem", fn, assets)
