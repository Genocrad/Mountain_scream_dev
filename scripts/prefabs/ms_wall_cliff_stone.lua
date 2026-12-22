local RegisterShaderMouse = require("ms_shader_mouse").Register
local RegisterOcclusionProp = require("ms_wall_occlusion").RegisterProp

local assets =
{
    Asset("ANIM", "anim/ms_wall_tree.zip"),
}

local function UpdateBillboardParams(inst)
    local x, y, z = inst.Transform:GetWorldPosition()
    local angle = math.rad(inst.Transform:GetRotation())
    inst.AnimState:SetFloatParams(x, y, z)
    -- The prop faces out from the wall; move its sort point one tile outward.
    inst.AnimState:SetSortWorldOffset(1 * math.cos(angle), -y + 1.25, -1 * math.sin(angle))
end

local function MakeCliffStone(name, symbol)
    local function fn()
        local inst = CreateEntity()

        -- Must be the first tag, before adding AnimState (see wagdrone_flying).
        inst:AddTag("can_offset_sort_pos")

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddSoundEmitter()
        inst.entity:AddNetwork()

        inst.AnimState:SetBank("ms_wall_tree")
        inst.AnimState:SetBuild("ms_wall_tree")
        inst.AnimState:PlayAnimation("idle")
        inst.AnimState:OverrideSymbol("tree", "ms_wall_tree", symbol)
        inst.AnimState:SetDefaultEffectHandle(resolvefilepath("shaders/rotation_vertical_shader.ksh"))

        inst.Transform:SetEightFaced()
        RegisterShaderMouse(inst, "rotation")
        RegisterOcclusionProp(inst)

        if not TheNet:IsDedicated() then
            inst:DoStaticTaskInTime(0, UpdateBillboardParams)
        end

        inst.entity:SetPristine()

        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("inspectable")
        inst:AddComponent("savedrotation")

        return inst
    end

    return Prefab(name, fn, assets)
end

return MakeCliffStone("ms_wall_stone_1", "stone_1"),
    MakeCliffStone("ms_wall_stone_2", "stone_2"),
    MakeCliffStone("ms_wall_stone_3", "stone_3")
