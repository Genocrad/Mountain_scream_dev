local assets =
{
    Asset("ANIM", "anim/ms_crystal.zip"),
}


local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddLight()
    inst.entity:AddNetwork()
    inst.entity:AddLight()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("ms_crystal")
    inst.AnimState:SetBuild("ms_crystal")
    inst.AnimState:PlayAnimation("idle")
    
    inst.Light:SetFalloff(0.9)
    inst.Light:SetIntensity(.5)
    inst.Light:SetRadius(1)
    inst.Light:SetColour(169/255, 231/255, 245/255)
    inst.Light:Enable(true)

    inst.pickupsound = "gem"
    
    MakeInventoryFloatable(inst, "med", 0.05, 0.68)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inventoryitem")

    inst:AddComponent("stackable")
    inst.components.stackable.maxsize = TUNING.STACK_SIZE_LARGEITEM

    inst:AddComponent("inspectable")
    
    return inst
end

return Prefab("ms_crystal", fn, assets)
