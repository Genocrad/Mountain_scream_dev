local assets =
{
    Asset("ANIM", "anim/screamer_sewingkit.zip"),
}

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("screamer_sewingkit")
    inst.AnimState:SetBuild("screamer_sewingkit")
    inst.AnimState:PlayAnimation("idle")

    MakeInventoryFloatable(inst, "small", 0.05, 0.8)

    inst.scrapbook_specialinfo = "SEWINGKIT"

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("finiteuses")
    inst.components.finiteuses:SetMaxUses(TUNING.SCREAMER_SEWINGKIT.USES)
    inst.components.finiteuses:SetUses(TUNING.SCREAMER_SEWINGKIT.USES)
    inst.components.finiteuses:SetOnFinished(inst.Remove)

    inst:AddComponent("screamersewingkit")
    
    ---------------------

    inst:AddComponent("inspectable")

    inst:AddComponent("inventoryitem")

    MakeHauntableLaunch(inst)

    return inst
end

return Prefab("screamer_sewingkit", fn, assets)