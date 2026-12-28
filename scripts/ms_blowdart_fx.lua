local FX = {}

FX.POISON = "ms_dart_poison_fx"
FX.WEAKNESS = "ms_dart_weakness_fx"

local function MakeFX(name, weakness)
	local build = weakness and "slingshotammo_slow_fx" or "acidsmoke"
	local assets = { Asset("ANIM", "anim/" .. build .. ".zip") }

	local function fn()
		local inst = CreateEntity()

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddNetwork()

		inst:AddTag("FX")
		inst:AddTag("NOCLICK")
		inst:AddTag("notarget")

		inst.AnimState:SetBank(build)
		inst.AnimState:SetBuild(build)
		inst.AnimState:SetFinalOffset(7)
		inst.AnimState:SetLightOverride(0.3)

		inst.entity:SetPristine()

		if not TheWorld.ismastersim then
			return inst
		end

		inst.persists = false
		return inst
	end

	return Prefab(name, fn, assets)
end

function FX.Prefabs()
	return MakeFX(FX.POISON, false), MakeFX(FX.WEAKNESS, true)
end

local function PlayPoison(inst)
	local fx = inst._fx
	if fx ~= nil and fx:IsValid() then
		fx._betweenpuffs = false
		fx:Show()
		fx.AnimState:PlayAnimation(fx._poisonanim)
		inst._fx_nextpoison = GetTime() + 2
	end
end

local function UpdateVisual(inst)
	local fx = inst._fx
	local target = inst.components.debuff.target
	if fx == nil or not fx:IsValid() then
		return
	end
	if target == nil or not target:IsValid() then
		fx:Remove()
		inst._fx = nil
		return
	end

	local now = GetTime()
	local alpha = inst._weakness and 0.85 or 0.8
	local scale = fx._basescale
	local pulsing = inst._fx_pulseuntil ~= nil and now < inst._fx_pulseuntil

	if pulsing then
		alpha = 1
		scale = scale * 1.2
	elseif inst._endtime ~= nil and inst._endtime - now <= 3 then
		local phase = math.floor(math.max(0, 3 - (inst._endtime - now)) / 0.5)
		if phase % 2 == 0 then
			alpha = 0.25
		end
	end

	if inst._weakness then
		fx.AnimState:SetMultColour(1, 1, 1, alpha)
		-- The original slow effect is black, so additive colour makes it brown-yellow.
		fx.AnimState:SetAddColour(0.85 * alpha, 0.55 * alpha, 0.15 * alpha, 0)
	else
		fx.AnimState:SetMultColour(0.45, 1, 0.3, alpha)
		fx.AnimState:SetAddColour(0, 0.15 * alpha, 0, 0)
		if now >= inst._fx_nextpoison then
			PlayPoison(inst)
		end
	end

	fx.Transform:SetScale(scale, scale, scale)

	if target:IsInLimbo() or not target.entity:IsVisible() then
		fx:Hide()
	elseif inst._weakness or not fx._betweenpuffs then
		fx:Show()
	else
		fx:Hide()
	end
end

function FX.Start(inst, target)
	if inst._fx ~= nil then
		return
	end

	local fx = SpawnPrefab(inst._weakness and FX.WEAKNESS or FX.POISON)
	if fx == nil then
		return
	end

	local size = "med"
	if target:HasAnyTag("smallcreature", "bird") then
		size = "small"
	elseif target:HasAnyTag("largecreature", "epic") then
		size = "large"
	end

	target:AddChild(fx)
	fx.Transform:SetPosition(0, 0, 0)
	inst._fx = fx
	fx._basescale = 1

	if inst._weakness then
		fx.AnimState:PlayAnimation("slow_pre_" .. size .. "_1")
		fx.AnimState:PushAnimation("slow_loop_" .. size .. "_1", true)
	else
		fx._poisonanim = size == "large" and "idle_2" or "idle_1"
		fx._basescale = size == "small" and 0.65 or (size == "large" and 1.4 or 0.85)
		fx:ListenForEvent("animover", function(fx)
			fx._betweenpuffs = true
			fx:Hide()
		end)
		PlayPoison(inst)
	end

	UpdateVisual(inst)
	inst._fx_task = inst:DoPeriodicTask(0.25, UpdateVisual)
end

function FX.Refresh(inst)
	if inst._fx ~= nil and inst._fx:IsValid() then
		inst._fx_pulseuntil = GetTime() + 0.5
		if not inst._weakness then
			PlayPoison(inst)
		end
		UpdateVisual(inst)
	end
end

function FX.Stop(inst)
	if inst._fx_task ~= nil then
		inst._fx_task:Cancel()
		inst._fx_task = nil
	end
	if inst._fx ~= nil then
		if inst._fx:IsValid() then
			inst._fx:Remove()
		end
		inst._fx = nil
	end
	inst._fx_pulseuntil = nil
end

return FX
