local TechTree = require("techtree")

local assets =
{
    Asset("ANIM", "anim/screamerhat.zip"),
}

local function OnAttackOther(inst, data)
  local target = data.target
  inst = inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
  if target then
    if inst.counter >= inst.counter_end  then
      if not target:HasOneOfTags({"lureplant", "spiderden", "chester", "hutch", "structure"}) then
        local blood = SpawnPrefab("ms_blood_player")
        blood.source = target
        blood.size = target:GetPhysicsRadius() + math.random() * 0.3
      end
      inst.counter = 0
      inst.counter_end = TUNING.SCREAMERHAT.COUNTER + math.random(0, TUNING.SCREAMERHAT.COUNTER_VARIANCE)
    else
      inst.counter = inst.counter + 1
    end
  end
end

local function onequip(inst, owner)
  owner.AnimState:OverrideSymbol("swap_hat", "screamerhat", "swap_hat")

  owner.AnimState:Show("HAT") 
  owner.AnimState:Show("HAIR_HAT")
  owner.AnimState:Hide("HAIR_NOHAT")
  owner.AnimState:Hide("HAIR")

  if owner.isplayer then
    owner.AnimState:Hide("HEAD")
    owner.AnimState:Show("HEAD_HAT")
    owner.AnimState:Show("HEAD_HAT_NOHELM")
    owner.AnimState:Hide("HEAD_HAT_HELM")
  end
  inst:ListenForEvent("onhitother", OnAttackOther, owner)
  owner:AddTag("bonemolder")
end

local function onunequip(inst, owner)
  
  owner.AnimState:ClearOverrideSymbol("swap_hat")
  owner.AnimState:ClearOverrideSymbol("swap_hat")
  owner.AnimState:Hide("HAT")
  owner.AnimState:Hide("HAIR_HAT")
  owner.AnimState:Show("HAIR_NOHAT")
  owner.AnimState:Show("HAIR")

  if owner.isplayer then
    owner.AnimState:Show("HEAD")
    owner.AnimState:Hide("HEAD_HAT")
    owner.AnimState:Hide("HEAD_HAT_NOHELM")
    owner.AnimState:Hide("HEAD_HAT_HELM")
  end
  if owner.sg then
    if owner.sg:HasStateTag("scream") then
      owner.sg:GoToState("idle")
    end
  end
  inst:RemoveEventCallback("onhitother", OnAttackOther, owner)
  owner.SoundEmitter:KillSound("scream")
  owner:RemoveTag("bonemolder")
end

local function OnCast()
end

local function CanCast(doer, _, pos, inst)
  if doer.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD) == inst then
    return true
  end
  return false
end

local function OnCastState(inst, action)
  if inst.sg:HasStateTag("scream") then
    return "ms_scream_pst"
  else
    return "ms_scream_pre"
  end
end

local function OnBroken(inst)
  inst:AddTag("broken")
  if inst.components.equippable ~= nil and inst.components.equippable:IsEquipped() then
    local owner = inst.components.inventoryitem.owner
    if owner ~= nil and owner.components.inventory ~= nil then
      local item = owner.components.inventory:Unequip(inst.components.equippable.equipslot)
      if item ~= nil then
        owner.components.inventory:GiveItem(item, nil, owner:GetPosition())
      end
    end
    inst:RemoveComponent("equippable")
  end
  inst.AnimState:PlayAnimation("broken")
  inst.components.inventoryitem:ChangeImageName("screamerhat_broken")
end    

local function OnRepaired(inst)
  inst:AddTag("broken")
  inst:AddComponent("equippable")
  inst.components.equippable.equipslot = EQUIPSLOTS.HEAD
  inst.AnimState:PlayAnimation("idle")
  inst.components.inventoryitem:ChangeImageName("screamerhat")
end    

local function GetSanity(inst)
  if TheWorld.components.bonefurniturewatcher then
    return TheWorld.components.bonefurniturewatcher:GetSanityBuff(inst.components.inventoryitem.owner)
  else
    return 0
  end
end

local function OnPickup(inst)
  inst.AnimState:PlayAnimation("idle")
  inst.Transform:SetScale(1,1,1)
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("screamerhat")
    inst.AnimState:SetBuild("screamerhat")
    inst.AnimState:PlayAnimation("idle")
    --inst.AnimState:SetMultColour(1, 1, 1, 0.6)

    inst:AddTag("sanity")

    inst:AddTag("hat")
    
    inst.foleysound = "dontstarve/movement/foley/krampuspack"

    local swap_data = {bank = "screamerhat", anim = "idle"}
    MakeInventoryFloatable(inst, "small", 0.2, 0.80, nil, nil, swap_data)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")

    inst:AddComponent("inventoryitem")

    inst:AddComponent("armor")
    inst.components.armor:InitCondition(TUNING.SCREAMERHAT.CONDITION, TUNING.SCREAMERHAT.ABSORTION)
    inst.components.armor:SetKeepOnFinished(true)
		inst.components.armor:SetOnFinished(OnBroken)
    
    inst:AddComponent("equippable")
    inst.components.equippable.equipslot = EQUIPSLOTS.HEAD

    inst.components.equippable:SetOnEquip(onequip)
    inst.components.equippable:SetOnUnequip(onunequip)
    inst.components.equippable:SetDappernessFn(GetSanity)
 
    inst:AddComponent("spellcaster")
    inst.components.spellcaster:SetSpellFn(OnCast)
    inst.components.spellcaster.canusefrominventory  = true
    inst.components.spellcaster:SetCanCastFn(CanCast)
    inst.components.spellcaster.deststate = OnCastState
    
    inst:AddComponent("ms_armoreater")
    inst.components.ms_armoreater.onrepaired = OnRepaired
    
    MakeHauntableLaunch(inst)
    
    inst.counter = 0
    inst.counter_end = TUNING.SCREAMERHAT.COUNTER + math.random(0, TUNING.SCREAMERHAT.COUNTER_VARIANCE)
    
    return inst
end

return Prefab("screamerhat", fn, assets)