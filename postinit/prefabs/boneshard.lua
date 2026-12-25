local AddPrefabPostInit = AddPrefabPostInit
local ENV = env
GLOBAL.setfenv(1, GLOBAL)


local function ReticuleTargetFn()
	return Vector3(ThePlayer.entity:LocalToWorldSpace(6.5, 0, 0))
end

local function ReticuleMouseTargetFn(inst, mousepos)
	if mousepos ~= nil then
		local x, y, z = inst.Transform:GetWorldPosition()
		local dx = mousepos.x - x
		local dz = mousepos.z - z
		local l = dx * dx + dz * dz
		if l <= 0 then
			return inst.components.reticule.targetpos
		end
		l = 6.5 / math.sqrt(l)
		return Vector3(x + dx * l, 0, z + dz * l)
	end
end

local function ReticuleUpdatePositionFn(inst, pos, reticule, ease, smoothing, dt)
	local x, y, z = inst.Transform:GetWorldPosition()
	reticule.Transform:SetPosition(x, 0, z)
	local rot = -math.atan2(pos.z - z, pos.x - x) / DEGREES
	if ease and dt ~= nil then
		local rot0 = reticule.Transform:GetRotation()
		local drot = rot - rot0
		rot = Lerp((drot > 180 and rot0 + 360) or (drot < -180 and rot0 - 360) or rot0, rot, dt * smoothing)
	end
	reticule.Transform:SetRotation(rot)
end

local function DelayedSpell(inst, doer, pos)
  local x, y, z = doer.Transform:GetWorldPosition()
  local proj = SpawnPrefab("ms_bone_proj")
  proj.Transform:SetPosition(x, y, z)
  
  proj.components.aimedprojectile.weapon = inst
  proj.components.aimedprojectile.damage = TUNING.MOUNTAIN_ALUMINUM_DAGGER.THROW_DAMAGE
      * (doer.components.combat ~= nil and doer.components.combat.damagemultiplier or 1)
  proj.components.aimedprojectile:Throw(doer, pos)
  
  proj.Physics:SetCollisionCallback(function(inst) inst:Remove() end)
  
end

local function SpellFn(inst, doer, pos)
  local x, y, z = doer.Transform:GetWorldPosition()
	local dist = 20
  local angle = math.atan2(x-pos.x, z-pos.z)
  for i=-4, 4 do
    local pos_changed = pos
    pos_changed = Vector3(x-math.sin(angle+i*2*DEGREES), pos.y, z-math.cos(angle+i*2*DEGREES))
    inst:DoTaskInTime(math.random()*0.1, function() DelayedSpell(inst, doer, pos_changed) end)
  end
  inst:DoTaskInTime(0.3, function(inst) 
    if inst.components.stackable then
      local item = inst.components.stackable:Get()
      item:Remove()
    end
  end)
  return true
end

local function StartAOETargeting(inst)
    inst.components.spellbook:SelectSpell(1)
    if ThePlayer.components.playercontroller then
        ThePlayer.components.playercontroller:StartAOETargetingUsing(inst)
    end
    ThePlayer.HUD:CloseSpellWheel()
end

local SPELLS =
{
	{
		label = STRINGS.SPELLS.MS_THROW_BONE,
		onselect = function(inst)
			inst.components.spellbook:SetSpellName(STRINGS.SPELLS.MS_THROW_BONE)
			if TheWorld.ismastersim then
				inst.components.spellbook:SetSpellFn(nil)
			end
		end,
		widget_scale = 0,
		hit_radius = 1,
	},
}

AddPrefabPostInit("boneshard", function(inst)
	
  inst:AddTag("throw_line")
  
  inst:AddComponent("aoetargeting")
	inst.components.aoetargeting:SetAlwaysValid(true)
	inst.components.aoetargeting:SetAllowRiding(true)
	inst.components.aoetargeting.reticule.reticuleprefab = "reticulelong"
	inst.components.aoetargeting.reticule.pingprefab = "reticulelongping"
	inst.components.aoetargeting.reticule.targetfn = ReticuleTargetFn
	inst.components.aoetargeting.reticule.mousetargetfn = ReticuleMouseTargetFn
	inst.components.aoetargeting.reticule.updatepositionfn = ReticuleUpdatePositionFn
	inst.components.aoetargeting.reticule.validcolour = { 1, .75, 0, 1 }
	inst.components.aoetargeting.reticule.invalidcolour = { .5, 0, 0, 1 }
	inst.components.aoetargeting.reticule.ease = true
	inst.components.aoetargeting.reticule.mouseenabled = true
  
  inst:AddComponent("spellbook")
  inst.components.spellbook:SetRequiredTag("bonemolder")
  inst.components.spellbook:SetRadius(0)
	inst.components.spellbook:SetFocusRadius(0)
	inst.components.spellbook:SetItems(SPELLS)
  inst.components.spellbook:SetOnOpenFn(StartAOETargeting)
  
  if not TheWorld.ismastersim then
    inst.StartAOETargeting = StartAOETargeting
    return
	end
  
  inst:AddComponent("aoespell")
	inst.components.aoespell:SetSpellFn(SpellFn)
  
end)
