local assets =
{
  Asset("ANIM", "anim/ms_bone_proj.zip"),
}
  
local function projectile_fn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddAnimState()
	inst.entity:AddSoundEmitter()
	inst.entity:AddNetwork()

	MakeInventoryPhysics(inst)
  inst.Physics:SetCollisionMask(
		COLLISION.GROUND,
		COLLISION.SMALLOBSTACLES
	)

	inst.AnimState:SetBank("ms_bone_proj")
	inst.AnimState:SetBuild("ms_bone_proj")
	inst.Transform:SetScale(1.3,1.3,1.3)
  inst.AnimState:PlayAnimation("idle"..math.random(1,6))
  
  inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
  
	inst:AddTag("FX")
	inst:AddTag("NOCLICK")
	inst:AddTag("projectile")

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	inst.persists = false
	inst.item = nil

	inst:AddComponent("aimedprojectile")
	inst.components.aimedprojectile:SetSpeed(TUNING.SCREAMERHAT.SPEED)
	inst.components.aimedprojectile:SetRange(TUNING.SCREAMERHAT.THROW_RANGE)
	inst.components.aimedprojectile:SetHitDist(TUNING.MOUNTAIN_ALUMINUM_DAGGER.HIT_DIST)
	inst.components.aimedprojectile:SetOnHitFn(inst.Remove)
	inst.components.aimedprojectile:SetOnMissFn(inst.Remove)
  inst.components.aimedprojectile.yspeed = 4 - math.random()*8
	inst.components.aimedprojectile:SetLaunchOffset(Vector3(0.4, 0.75, 0))

	return inst
end

return Prefab("ms_bone_proj", projectile_fn, assets)