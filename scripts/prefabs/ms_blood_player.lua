local assets =
{
    Asset("ANIM", "anim/ms_blood_player.zip"),
}

local function OnCollide(inst, other)
  print(other)
  if (other ~= nil and other:IsValid() and inst:IsValid()) then
    if other:HasTag("bonemolder") then
      if other.components.health then
        other.components.health:DoDelta(TUNING.SCREAMERHAT.HEAL)
      end
      local fx = SpawnPrefab("ms_blood_heal_fx")
      fx.entity:AddFollower()
      fx.Follower:FollowSymbol(other.GUID, "headbase")
      
      inst.AnimState:PlayAnimation("land")
      inst:DoTaskInTime(2, function(inst) ErodeAway(inst) end)
      inst.Physics:SetCollisionCallback(nil)
      inst.Physics:SetCollisionMask(
        COLLISION.WORLD
      )
    end
  end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddDynamicShadow()
    inst.entity:AddNetwork()
    
    local phys = inst.entity:AddPhysics()
    phys:SetMass(2)
    phys:SetFriction(.2)
    phys:SetDamping(0)
    phys:SetRestitution(.5)
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
    phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES,
    COLLISION.CHARACTERS
    )
    phys:SetCylinder(0.5, 2)

    inst.persists = false
    
    inst.AnimState:SetBuild("ms_blood_player")
    inst.AnimState:SetBank("ms_blood_player")
    inst.AnimState:PlayAnimation("cough_out")
    inst.AnimState:PushAnimation("flight_cycle", true)
    
    inst.entity:SetPristine()
    
    if not TheWorld.ismastersim then
        return inst
    end
    
    phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES,
    COLLISION.MS_CLOUDS,
    COLLISION.CHARACTERS
    )
    
    phys:SetCollisionCallback(OnCollide)
    
    inst:DoTaskInTime(0, function(inst)
      if not inst.size then
        inst.size = 1
      end
      if inst.source then
        local x,y,z = inst.source.Transform:GetWorldPosition()
        inst.Transform:SetPosition(x,y,z)
        Launch2(inst, inst.source, inst.size*8, 1, 2, 0, 2) 
      end
    end)
    
    inst:DoTaskInTime(TUNING.SCREAMERHAT.DECAY, function(inst) inst.AnimState:PlayAnimation("land") end)
    inst:DoTaskInTime(TUNING.SCREAMERHAT.DECAY+0.4, function(inst) ErodeAway(inst) end)
    
    -- Grgrgrgr. Why is this called upon spawn? 
    --inst.OnEntitySleep = function(inst) inst:Remove() end
    
    return inst
end

return Prefab("ms_blood_player", fn, assets)
