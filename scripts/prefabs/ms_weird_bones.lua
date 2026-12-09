local assets =
{
    Asset("ANIM", "anim/ms_weird_bone.zip"),
}

local function makebone(typ)
    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddLight()
        inst.entity:AddNetwork()

        MakeInventoryPhysics(inst)

        inst.AnimState:SetBank("ms_weird_bone")
        inst.AnimState:SetBuild("ms_weird_bone")
        inst.AnimState:PlayAnimation("idle"..typ)

        inst:AddTag("irreplaceable")
        inst:AddTag("weird_bone")
        
        inst.pickupsound = "rock"
        
        MakeInventoryFloatable(inst, "med", 0.05, 0.68)

        inst.entity:SetPristine()

        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("inventoryitem")

        inst:AddComponent("inspectable")
        
        table.insert(TheWorld.components.mountainscreamerspawner.bonesfound, inst)
        
        return inst
    end
    return Prefab("ms_weird_bone_"..typ, fn, assets)
end

return makebone(1), makebone(2), makebone(3) 