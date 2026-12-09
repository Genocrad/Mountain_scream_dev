-------------------------------------------------------
-- Tau: Making a separate file as this ones do not function the same
--------------------------------------------------------

local DEFAULT_WORK_LEFT = TUNING.MS_BONE_STRUCTURES.WORK_LEFT
local RESTORE_TIMER = "restore"

------------------------------------------------------------------------------------------------------------------------

local function SpawnHitFx(inst)
	local fxname = inst._hit_fx
	if fxname == nil then
		return
	end
	local fx = SpawnPrefab(fxname)
	if fx ~= nil then
		fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
	end
end

------------------------------------------------------------------------------------------------------------------------

local function OnWork(inst, worker, workleft)
	if worker ~= nil then
		local sound = inst._work_sound
		if sound ~= nil then
			inst.SoundEmitter:PlaySound(sound)
		end
	end

	if workleft > 0 then
		inst.AnimState:PlayAnimation("hit"..inst._type)
		inst.AnimState:PushAnimation("idle"..inst._type, true)
	end
end

local function OnWorkFinish(inst)
  SpawnHitFx(inst)
  if inst.components.lootdropper then
    inst.components.lootdropper:DropLoot()
  end
  inst:Remove()
end

---------------------------------------------------------------------------------------------------------

local function MakeBoneStructure(def)
  SetSharedLootTable(def.name,
  {
    {'boneshard',              1.00},
    {'boneshard',              0.50},
    {'boneshard',              0.50},
  })

	local assets =
	{
		Asset("ANIM", "anim/ms_bone_decor.zip"),
	}

	local prefabs =
	{
		def.hit_fx,
	}

	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddSoundEmitter()
		inst.entity:AddNetwork()
    inst.entity:AddMiniMapEntity()

    inst.MiniMapEntity:SetIcon(def.minimap..".tex")
    
		if def.obstacle_radius ~= nil then
			MakeObstaclePhysics(inst, def.obstacle_radius)
		end

		if def.has_light then
			inst.entity:AddLight()
			inst.Light:SetFalloff(0.9)
			inst.Light:SetIntensity(0.6)
			inst.Light:SetRadius(2.5)
			inst.Light:SetColour(1, 0.65, 0.35)
			inst.Light:Enable(true)
		end
    inst._type = def._type or 1
    
		inst.AnimState:SetBank(def.bank)
		inst.AnimState:SetBuild(def.build)
		inst.AnimState:PlayAnimation("idle"..inst._type, true)

		inst:AddTag("structure")


		inst.scrapbook_anim = "idle"

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		
		inst._hit_fx = def.hit_fx
		inst._work_sound = def.work_sound
		inst._throw_only = def.throw_only == true
		inst._work_left = def.work_left or DEFAULT_WORK_LEFT

		inst:AddComponent("inspectable")
		inst:AddComponent("lootdropper")
    inst.components.lootdropper:SetChanceLootTable(def.name)
		inst:AddComponent("workable")
		inst.components.workable:SetWorkAction(def.work_action)
		inst.components.workable:SetWorkLeft(inst._work_left)
		inst.components.workable.savestate = true
		inst.components.workable:SetOnWorkCallback(OnWork)
		inst.components.workable:SetOnFinishCallback(OnWorkFinish)
    
    AddSelfToFurnitureWatcher(inst)
    
		return inst
	end

	return Prefab(def.name, fn, assets, prefabs)
end

------------------------------------------------------------------------------------------------------------------------

return MakeBoneStructure({
		name = "ms_bone_stake_1",
    _type = 1,
		bank = "ms_bone_decor",
		build = "ms_bone_decor",
		work_action = ACTIONS.HAMMER,
		work_sound = "dontstarve/wilson/destroy_stone",
		hit_fx = "collapse_small",
		obstacle_radius = 0.5,
    minimap = "ms_bone_stake",
	}),
  MakeBoneStructure({
		name = "ms_bone_stake_2",
    _type = 2,
		bank = "ms_bone_decor",
		build = "ms_bone_decor",
		work_action = ACTIONS.HAMMER,
		work_sound = "dontstarve/wilson/destroy_stone",
		hit_fx = "collapse_small",
		obstacle_radius = 0.5,
    minimap = "ms_bone_stake",
	}),
  MakeBoneStructure({
		name = "ms_bone_stake_3",
    _type = 3,
		bank = "ms_bone_decor",
		build = "ms_bone_decor",
		work_action = ACTIONS.HAMMER,
		work_sound = "dontstarve/wilson/destroy_stone",
		hit_fx = "collapse_small",
		obstacle_radius = 0.5,
    minimap = "ms_bone_stake",
	}),
  MakeBoneStructure({
		name = "ms_bone_chest",
    _type = 4,
		bank = "ms_bone_decor",
		build = "ms_bone_decor",
		work_action = ACTIONS.HAMMER,
		work_sound = "dontstarve/wilson/destroy_stone",
		hit_fx = "collapse_small",
		obstacle_radius = 0.5,
    minimap = "ms_bone_chest",
	})
	
