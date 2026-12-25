
local assets =
{
    Asset("ANIM", "anim/ms_crystal_rock.zip"),
}

local prefabs =
{
  "mountain_suspicious_ore"
}

local function OnTimerDone(inst)
    inst.components.workable:SetWorkLeft(TUNING.MS_CRYSTAL_ROCK.WORK_3)
    inst.components.workable:SetWorkable(true)
    inst.AnimState:PlayAnimation("idle3")      
    inst.Light:Enable(true)
end

local function OnWorkFinished(inst, worker)
    inst.Light:Enable(false)
    local pt = inst:GetPosition()
    SpawnPrefab("glass_fx").Transform:SetPosition(pt.x, pt.y, pt.z)
    for i=1, 3 do
        local item = SpawnPrefab("ms_crystal")
        item.Transform:SetPosition(pt.x, pt.y, pt.z)
        Launch2(item, inst, 1, 2, 2, 2)
    end
    inst.components.workable:SetWorkable(false)
    inst.components.timer:StartTimer("regenerate", TUNING.MS_CRYSTAL_ROCK.REGEN_PERIOD + math.random(-TUNING.MS_CRYSTAL_ROCK.REGEN_VARIANCE, TUNING.MS_CRYSTAL_ROCK.REGEN_VARIANCE))
end

local function OnWork(inst, worker, workleft)
    local pt = inst:GetPosition()
    SpawnPrefab("glass_fx").Transform:SetPosition(pt.x, pt.y, pt.z)
    if workleft <= 0 then
        inst.AnimState:PlayAnimation("idle_3")
    elseif workleft <= TUNING.MS_CRYSTAL_ROCK.WORK_3 then
        inst.AnimState:PlayAnimation("idle_2")
    elseif workleft <= TUNING.MS_CRYSTAL_ROCK.WORK_2 then
        inst.AnimState:PlayAnimation("idle_1")
    else
        inst.AnimState:PlayAnimation("idle")    
    end
end

local function fn()

    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddNetwork()
    inst.entity:AddLight()
    
    MakeObstaclePhysics(inst, 1)

    inst.AnimState:SetBank("ms_crystal_rock")
    inst.AnimState:SetBuild("ms_crystal_rock")
    inst.AnimState:PlayAnimation("idle")

    inst.Light:SetFalloff(0.9)
    inst.Light:SetIntensity(.5)
    inst.Light:SetRadius(1)
    inst.Light:SetColour(169/255, 231/255, 245/255)
    inst.Light:Enable(true)

    inst.MiniMapEntity:SetIcon("ms_crystal_rock.tex")

    inst:AddTag("rock")

    inst.entity:SetPristine()
    
    if not TheWorld.ismastersim then
        return inst
    end

    local workable = inst:AddComponent("workable")
    workable:SetWorkAction(ACTIONS.MINE)
    workable:SetWorkLeft(TUNING.MS_CRYSTAL_ROCK.WORK_1)
    workable:SetOnWorkCallback(OnWork)
    workable:SetOnFinishCallback(OnWorkFinished)
    workable:SetWorkable(true)

    inst:AddComponent("inspectable")
    inst.components.inspectable.nameoverride = "ROCK"

    inst:AddComponent("savedrotation")

    inst:AddComponent("timer")

    local childspawner = inst:AddComponent("childspawner")
    childspawner:SetRegenPeriod(TUNING.MS_CRYSTAL_ROCK.CHILDREGEN_TIME)
    childspawner:SetSpawnPeriod(0)
    childspawner:StartSpawning()
    childspawner.childname = "ms_crystal_shocker"
    childspawner.childreninside = 1
    childspawner.maxchildren = 1

    inst:ListenForEvent("timerdone", OnTimerDone)

    MakeHauntableWork(inst)
    
    return inst

end

return Prefab("ms_crystal_rock", fn, assets, prefabs)


