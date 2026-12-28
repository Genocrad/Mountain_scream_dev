require("stategraphs/commonstates")

local AOEUtil = require("aoeutil")

--------------------------------------------------------------------------
-- Some stuff for grab targets
--------------------------------------------------------------------------

local function SoundPath(inst, event)
    return inst:SoundPath(event)
end

local function DoHurtSound(inst)
  if inst:HasTag("player") then
    if inst.hurtsoundoverride ~= nil then
        inst.SoundEmitter:PlaySound(inst.hurtsoundoverride, nil, inst.hurtsoundvolume)
    elseif not inst:HasTag("mime") then
        inst.SoundEmitter:PlaySound((inst.talker_path_override or "dontstarve/characters/")..(inst.soundsname or inst.prefab).."/hurt", nil, inst.hurtsoundvolume)
    end
  elseif inst:HasTag("merm") then
    inst.SoundEmitter:PlaySound(inst.sounds.hit)
  elseif inst:HasTag("spider") then
    inst.SoundEmitter:PlaySound(SoundPath(inst, "hit_response"))
  elseif inst:HasTag("manrabbit") then
    inst.SoundEmitter:PlaySound("dontstarve/creatures/bunnyman/hurt")
  elseif inst:HasTag("pig") then
    inst.SoundEmitter:PlaySound("dontstarve/pig/oink")
  end
end

--------------------------------------------------------------------------

local SCREAM_DRAIN_MUST = { "_combat", "_health" }
local SCREAM_DRAIN_CANT = { "INLIMBO", "flight", "invisible", "notarget", "playerghost", "mountain_screamer", "FX", "DECOR" }

-- 熊獾式攻击摧毁建筑
local WORK_RADIUS_PADDING = 0.5
local COLLAPSIBLE_WORK_ACTIONS =
{
	CHOP = true,
	DIG = true,
	HAMMER = true,
	MINE = true,
}
local COLLAPSIBLE_TAGS = { "NPC_workable" }
for k, v in pairs(COLLAPSIBLE_WORK_ACTIONS) do
	table.insert(COLLAPSIBLE_TAGS, k.."_workable")
end
local NON_COLLAPSIBLE_TAGS = { "FX", "DECOR", "INLIMBO" }

local function DestroyStuff(inst, dist, radius)
	local x, y, z = inst.Transform:GetWorldPosition()
	if dist ~= nil and dist ~= 0 then
		local theta = inst.Transform:GetRotation() * DEGREES
		x = x + dist * math.cos(theta)
		z = z - dist * math.sin(theta)
	end
	radius = radius or TUNING.MOUNTAIN_SCREAMER.DESTROY_WORK_RADIUS
	for i, v in ipairs(TheSim:FindEntities(x, y, z, radius + WORK_RADIUS_PADDING, nil, NON_COLLAPSIBLE_TAGS, COLLAPSIBLE_TAGS)) do
		if v:IsValid() and not v:IsInLimbo() and v.components.workable ~= nil then
			local work_action = v.components.workable:GetWorkAction()
			local isworkable =
				(work_action == nil and v:HasTag("NPC_workable")) or
				(v.components.workable:CanBeWorked() and work_action ~= nil and COLLAPSIBLE_WORK_ACTIONS[work_action.id])
			if isworkable then
				SpawnPrefab("collapse_small").Transform:SetPosition(v.Transform:GetWorldPosition())
				v.components.workable:Destroy(inst)
			end
		end
	end
end
local function RemoveTag(inst)
  inst:RemoveTag("tempnontarget")
end
local function DoAttack(inst, swipe_angle, hardlanding, givetempprotection, isgrab) 
  local x,y,z = inst.Transform:GetWorldPosition()
  local angle = -math.rad(inst.Transform:GetRotation())
  -- +0.3 As otherwise you can just hit it with a spear.
  for i, v in ipairs(TheSim:FindEntities(x, y, z, TUNING.MOUNTAIN_SCREAMER.ATTACK_RANGE+0.3, {"_health"}, {"NOCLICK", "FX", "DECOR", "playerghost", "INLIMBO", "tempnontarget", "mountain_screamer"})) do       
    if v:IsValid() and not v.components.health:IsDead() then
      local vx, vy, vz = v.Transform:GetWorldPosition()
      if IsWithinAngle(Vector3(x-math.cos(angle),y,z-math.sin(angle)), Vector3(math.cos(angle), 0, math.sin(angle)), swipe_angle/RADIANS, Vector3(vx, vy, vz)) then
        if isgrab and v:HasTag("player") and not inst.grabtarget then
          inst.grabtarget = v
          v:AddTag("tempnontarget")
          v:DoTaskInTime(1, RemoveTag)
          v.entity:AddFollower()
          v.Follower:FollowSymbol(inst.GUID, "grab_follow", nil, nil, nil, true, true)
          v.sg:GoToState("incapacitated")
        elseif inst._enraged and not inst.grabtarget and TUNING.MOUNTAIN_SCREAMER.PREFAB_TO_ANIM[v.prefab] then
          inst.grabtarget = v
          v:AddTag("tempnontarget")
          v.entity:AddFollower()
          v.Follower:FollowSymbol(inst.GUID, "grab_follow", nil, nil, nil, true, true)
          v:StopBrain("grab")
          v.components.combat:SetTarget(nil)
          v.components.locomotor:Stop()
          v.AnimState:PlayAnimation(TUNING.MOUNTAIN_SCREAMER.PREFAB_TO_ANIM[v.prefab], true)
        else
          inst.components.combat:DoAttack(v)
          if givetempprotection then
            v:AddTag("tempnontarget")
            v:DoTaskInTime(1, RemoveTag)
          end  
          v:PushEvent("knockback", {
            knocker = inst,
            radius = TUNING.MOUNTAIN_SCREAMER.ATTACK_RANGE,
            strengthmult = TUNING.MOUNTAIN_SCREAMER.ATTACK_KNOCKBACK_STRENGTH,
            forcelanded = not hardlanding,
          })
        end
      end
    end
  end

  DestroyStuff(inst, TUNING.MOUNTAIN_SCREAMER.DESTROY_WORK_DIST, TUNING.MOUNTAIN_SCREAMER.DESTROY_WORK_RADIUS)
end

local function ChooseIdleAnim(inst)
	if inst._stalking then
		return "idolidle"
	end
	if not inst._engaged then
		local r = math.random()
		if r < 0.55 then
			return "idolidle"
		elseif r < 0.8 then
			return "idle"
		end
		return "idleshake"
	end
	local r = math.random()
	if r < 0.7 then
		return "idle"
	elseif r < 0.9 then
		return "idleshake"
	end
	return "idolidle"
end

-- 官方击飞没有单独 API：打中后 PushEvent("knockback", ...)；范围技用 AOEUtil.Attack
local BLINK_AOE_TAGS
local function GetBlinkAOETags()
	if BLINK_AOE_TAGS == nil then
		BLINK_AOE_TAGS = AOEUtil.AttackTagSet()
		BLINK_AOE_TAGS:AppendCantTags("playerghost", "mountain_screamer", "FX", "DECOR")
	end
	return BLINK_AOE_TAGS
end

local function ClearScreamBloodFx(target)
	if target == nil then
		return
	end
	if target._ms_scream_blood_fx ~= nil then
		if target._ms_scream_blood_fx:IsValid() then
			target._ms_scream_blood_fx:Remove()
		end
		target._ms_scream_blood_fx = nil
	end
end

local function ClearScreamAffected(inst)
  inst.SoundEmitter:KillSound("scream")
	local affected = inst.sg ~= nil and inst.sg.statemem.scream_affected or nil
	if affected ~= nil then
		for target in pairs(affected) do
			ClearScreamBloodFx(target)
		end
		inst.sg.statemem.scream_affected = nil
	end
end

local function EnsureScreamBloodFx(target)
	if target._ms_scream_blood_fx ~= nil and target._ms_scream_blood_fx:IsValid() then
		return
	end
	local fx = SpawnPrefab("ms_blood_fx")
	if fx == nil then
		return
	end
	fx.entity:SetParent(target.entity)
	fx.Transform:SetPosition(0, 0, 0)
	target._ms_scream_blood_fx = fx
	fx:ListenForEvent("onremove", function()
		if target._ms_scream_blood_fx == fx then
			target._ms_scream_blood_fx = nil
		end
	end)
end
-- 飞行吸血粒子：与挂身 ms_blood_fx 并存；尖啸结束不打断，飞到 Screamer 后 land 再回血
local function SpawnScreamBloodingFx(screamer, victim, heal)
	if screamer == nil or not screamer:IsValid() or victim == nil or not victim:IsValid() then
		return
	end
	local fx = SpawnPrefab("ms_blooding_fx")
	if fx == nil then
		return
	end
	local x, y, z = victim.Transform:GetWorldPosition()
	local spawn_y = TUNING.MOUNTAIN_SCREAMER.SCREAM_BLOODING_FX_SPAWN_Y or 1.2
	fx.Transform:SetPosition(x, spawn_y, z)
	fx:Launch(screamer, heal)
end

local function ApplyScreamFear(player)
	if player == nil or not player:IsValid() or player:HasTag("playerghost") then
		return
	end
	if player.components.health == nil or player.components.health:IsDead() then
		return
	end
	-- 必须走联网 debuff：MindControlOver 只在「该玩家客户端」收 mindcontrollevel
	-- 纯服务端 PushEvent 看不到黑影占屏
	if player.AddDebuff ~= nil then
		player:AddDebuff("ms_scream_fear", "ms_scream_fear")
	elseif player.components.debuffable ~= nil then
		player.components.debuffable:AddDebuff("ms_scream_fear", "ms_scream_fear")
	end
end

local function DoScreamFearPulse(inst)
	if inst == nil or not inst:IsValid() or inst.components.health == nil or inst.components.health:IsDead() then
		return
	end
	-- 仅尖啸仍在持续时触发；被铝器打断则不恐惧
	if inst.sg == nil or not inst.sg:HasStateTag("screaming") then
		return
	end
	local x, y, z = inst.Transform:GetWorldPosition()
	local range = TUNING.MOUNTAIN_SCREAMER.SCREAM_RANGE
	for i, v in ipairs(TheSim:FindEntities(x, y, z, range, { "player" }, { "playerghost", "INLIMBO" })) do
		if v:IsValid() and not (v.components.health ~= nil and v.components.health:IsDead()) then
			ApplyScreamFear(v)
		end
	end
end

local function CancelPendingScreamFear(inst)
	if inst.sg ~= nil and inst.sg.statemem.fear_task ~= nil then
		inst.sg.statemem.fear_task:Cancel()
		inst.sg.statemem.fear_task = nil
	end
end

local function ScheduleScreamFear(inst)
	CancelPendingScreamFear(inst)
	local delay = TUNING.MOUNTAIN_SCREAMER.SCREAM_FEAR_DELAY or 5
	inst.sg.statemem.fear_task = inst:DoTaskInTime(delay, function(inst)
		if inst.sg ~= nil then
			inst.sg.statemem.fear_task = nil
		end
		DoScreamFearPulse(inst)
	end)
end

local function DoScreamDrain(inst)
	local x, y, z = inst.Transform:GetWorldPosition()
	local range = TUNING.MOUNTAIN_SCREAMER.SCREAM_RANGE
	local player_dmg = TUNING.MOUNTAIN_SCREAMER.SCREAM_PLAYER_DAMAGE
	local creature_dmg = TUNING.MOUNTAIN_SCREAMER.SCREAM_CREATURE_DAMAGE
	local sanity_drain = TUNING.MOUNTAIN_SCREAMER.SCREAM_PLAYER_SANITY
	local heal_ratio = TUNING.MOUNTAIN_SCREAMER.SCREAM_HEAL_RATIO
	local panic_time = TUNING.MOUNTAIN_SCREAMER.SCREAM_PANIC_TIME
	local prev_affected = inst.sg.statemem.scream_affected or {}
	local now_affected = {}

	for i, v in ipairs(TheSim:FindEntities(x, y, z, range, SCREAM_DRAIN_MUST, SCREAM_DRAIN_CANT)) do
		if v:IsValid()
			and v.components.health ~= nil
			and not v.components.health:IsDead()
			and not v.components.health:IsInvincible()
			and inst.components.combat:CanTarget(v)
		then
			local is_player = v:HasTag("player")
			local dmg = is_player and player_dmg or creature_dmg
			local hp_before = v.components.health.currenthealth
			dmg = dmg * require("ms_blowdart_common").GetDamageMultiplier(inst)
			v.components.health:DoDelta(-dmg, false, "mountain_screamer_scream", false, inst, true)
			local dealt = math.max(0, hp_before - v.components.health.currenthealth)
			local heal = dealt * heal_ratio

			if is_player then
				if v.components.sanity ~= nil then
					v.components.sanity:DoDelta(-sanity_drain)
				end

        if inst._enraged then
          if v.components.mightiness then
            v.components.mightiness:DoDelta(-1, true)
          end
          if v.components.singinginspiration then
            v.components.singinginspiration:DoDelta(-1, true)
          end
          -- A bit cruel imo
          --if v.components.upgrademoduleowner and math.random()>0.1 then 
          --  v.components.upgrademoduleowner:DoDeltaCharge(-1)
          --end
          if v.components.wereness then
            v.components.wereness:DoDelta(-1)
          end
        end
        
			else
				if v.components.hauntable ~= nil then
					v.components.hauntable:Panic(panic_time)
				end
			end

			EnsureScreamBloodFx(v)
			if dealt > 0 then
				SpawnScreamBloodingFx(inst, v, heal)
			end
			now_affected[v] = true
		end
	end

	for target in pairs(prev_affected) do
		if now_affected[target] == nil then
			ClearScreamBloodFx(target)
		end
	end
	inst.sg.statemem.scream_affected = now_affected
  -- Do not force the players to wait forever, schedule the end if no players are nearby.
  -- Huh? why table.getn does not work? Da fuck?
  local isitfalse
  for k, v in pairs(now_affected) do
    isitfalse = true
  end
  if not isitfalse and not inst.sg.statemem.scheduled_end then
    inst:DoTaskInTime(TUNING.MOUNTAIN_SCREAMER.SCREAM_DELAY_END, function(inst) inst.sg:GoToState("scream_pst") end)
    inst.sg.statemem.scheduled_end = true
  end
end

local function IsMsTechnicalTile(tile)
  return tile == WORLD_TILES.VOID_TECHNICAL or
  tile == WORLD_TILES.MS_MOUNTAIN_LOW_TECHNICAL or
  tile == WORLD_TILES.MS_MOUNTAIN_LOW_2_TECHNICAL or
  tile == WORLD_TILES.MS_MOUNTAIN_HIGH_TECHNICAL or
  tile == WORLD_TILES.MS_PERMAFROST_TECHNICAL or 
  tile == WORLD_TILES.MS_BRIDGE or 
  (not tile == 1 and not TileGroupManager:IsLandTile(tile))
end

local function GetBlinkLandingPos(target)
	local x, y, z = target.Transform:GetWorldPosition()
  -- Way to easy to dodge. Like we need to just stay at the same spot so it does land
  -- Hmmmm... Let's account how player moves into the position!
  if target.components.locomotor then
    local speed = target.components.locomotor:GetWalkSpeed()
    local angle = -math.rad(target.Transform:GetRotation())
    -- Sometimes, target will not move, obviously
    if target.sg:HasStateTag("moving") and not IsMsTechnicalTile(TheWorld.Map:GetTileAtPoint(x + speed * math.cos(angle), 0, z + speed * math.sin(angle))) then
      x,z  = x + speed * math.cos(angle), z + speed * math.sin(angle)
    end
  end
  return Vector3(x, 0, z)
end

local function CanBlinkTo(inst, target)
	if target == nil or not target:IsValid() then
		return false
	end
	if inst.components.timer:TimerExists("blink_cd") then
		return false
	end
	local dsq = inst:GetDistanceSqToInst(target)
	local min = TUNING.MOUNTAIN_SCREAMER.BLINK_MIN_DIST
	local max = TUNING.MOUNTAIN_SCREAMER.BLINK_RANGE
	return dsq >= min * min and dsq <= max * max
end

local function ClearBlinkWarning(inst)
	local fx = inst.sg.statemem.blink_fx
	if fx ~= nil then
		inst.sg.statemem.blink_fx = nil
		if fx:IsValid() then
			fx:Remove()
		end
	end
end

local function SpawnBlinkWarning(inst, pos)
	ClearBlinkWarning(inst)
	local fx = SpawnPrefab("warningshadow")
	if fx ~= nil then
		fx.Transform:SetPosition(pos.x, 0, pos.z)
		local s = TUNING.MOUNTAIN_SCREAMER.BLINK_WARNING_SCALE
		fx.Transform:SetScale(s, s, s)
		inst.sg.statemem.blink_fx = fx
	end
	return fx
end

local function DoBlinkImpact(inst)
	ClearBlinkWarning(inst)

	-- 已 Teleport 到落点；官方 AOEUtil：范围内 DoAttack，有 knockback_str 才击飞
	local old = inst.components.combat.defaultdamage
	inst.components.combat:SetDefaultDamage(TUNING.MOUNTAIN_SCREAMER.BLINK_DAMAGE)
	AOEUtil.Attack(inst, {
		radius = TUNING.MOUNTAIN_SCREAMER.BLINK_HIT_RADIUS,
		knockback_str = TUNING.MOUNTAIN_SCREAMER.BLINK_KNOCKBACK_STRENGTH,
		knockback_heavystr = 1,
		knockback_forcelanded = false,
	}, GetBlinkAOETags())
	inst.components.combat:SetDefaultDamage(old)
	DestroyStuff(inst, 0, TUNING.MOUNTAIN_SCREAMER.BLINK_HIT_RADIUS)

	ShakeAllCameras(CAMERASHAKE.FULL, 0.55, 0.03, 0.35, inst, 28)
end

------------------------------------------------------
-- The attack scheme is something like this:
-- 
--                 cast rancor
--                  /\
--                  |
--                  |
--                 can we cast small special attack? ->  teleport attack on the player
--                  /\                                        
--                  |                                   cast big special attack           cast small special attack
--                  | yes                                    /\                                   /\
--  start(idle) -- enemy far              ------> can we cast big special attack -> can we cast small special attack? -> attack normally
--
-- smal special attacks are: cast rancor and dash attack and rarely blink
-- big attacks are: whirlpool and scream
-------------------------------------------------------

local function ChooseAttackCloseCombat(inst, target)
	if target == nil or not target:IsValid() then
		return false
	end
  if not inst._true_bossfight then
    local state = weighted_random_choice(TUNING.MOUNTAIN_SCREAMER.WEIGHTS_NONBOSS)
    inst.sg:GoToState(state, target)
    return true
  elseif not inst.components.timer:TimerExists("big_special_cd") then
    local state = weighted_random_choice(TUNING.MOUNTAIN_SCREAMER.WEIGHTS_BIG)
    inst.sg:GoToState(state, target)
    return true
  elseif not inst.components.timer:TimerExists("small_special_cd") then
    local state = weighted_random_choice(TUNING.MOUNTAIN_SCREAMER.WEIGHTS_SMALL)
    inst.sg:GoToState(state, target)
    return true
  else
    inst.sg:GoToState("attack", target)
    return true
  end
end

-- More special attacks the less hp the boss has.
local function GetCDSmall(inst)
  if inst.components.health and not inst.components.health:IsDead() then
    return (TUNING.MOUNTAIN_SCREAMER.SMALL_SPECIAL_CD + math.random()*TUNING.MOUNTAIN_SCREAMER.SMALL_SPECIAL_DEVIATION) * (inst.components.health:GetPercent()*0.5 + 0.5)
  end
end


local function GetCDBig(inst)
  if inst.components.health and not inst.components.health:IsDead() then
    return (TUNING.MOUNTAIN_SCREAMER.BIG_SPECIAL_CD + math.random()*TUNING.MOUNTAIN_SCREAMER.BIG_SPECIAL_DEVIATION) * (inst.components.health:GetPercent()*0.5 + 0.5)
  end
end
--------------------------------------------------------------------------

local events =
{
	CommonHandlers.OnLocomote(false, true),
	CommonHandlers.OnSink(),
	CommonHandlers.OnFallInVoid(),
	CommonHandlers.OnDeath(),

  
  EventHandler("rooted", function(inst, data)
		if inst._enraged then
      if inst.components.combat.target then
        inst.sg:GoToState("blink_out", inst.components.combat.target)
        inst:RemoveComponent("rooted")
      end
		end
	end),
    
  EventHandler("doattack", function(inst, data)
		if inst._stalking or inst.sg:HasStateTag("busy") or inst.components.health:IsDead() then
			return
		end
		ChooseAttackCloseCombat(inst, data ~= nil and data.target or inst.components.combat.target)
	end),
  
	EventHandler("attacked", function(inst, data)
		if inst.components.health:IsDead() then
			return
		end
		-- 注视态开战：prefab 切 taunt，不播 hit
		if inst._stalking or inst._just_engaged_from_stalk or inst.sg.currentstate.name == "taunt" then
			inst._just_engaged_from_stalk = nil
			return
		end
		if inst.sg:HasStateTag("screaming") then
			-- 打断由 prefab OnAttacked → ms_screamer_screambreak 处理
			return
		end
		if not inst.sg:HasStateTag("busy") or inst.sg:HasStateTag("caninterrupt") then
			if not CommonHandlers.HitRecoveryDelay(inst, TUNING.MOUNTAIN_SCREAMER.HIT_RECOVERY) then
				inst.sg:GoToState("hit")
			end
		end
	end),

	EventHandler("ms_screamer_leave", function(inst)
		if inst.components.health:IsDead() or inst.sg:HasStateTag("dead") then
			return
		end
		-- 胜利笑进行中 / 等待胜利笑：先笑完（由 laugh_pst 再 leave）
		if inst.sg:HasStateTag("laughing") then
			inst._leave_after_victory_laugh = true
			return
		end
		if inst._wants_victory_laugh then
			inst._leave_after_victory_laugh = true
			return
		end
		if not inst.sg:HasStateTag("leaving") then
			inst.sg:GoToState("leave")
		end
	end),

	-- 注视跟随 / 交战跨层（坠落换层）：disappear → 目标附近 → appear
	-- 尖啸中忽略；其它 busy 由 prefab 置 _wants_relocate，idle 再消化
	EventHandler("ms_screamer_stalkrelocate", function(inst)
		if inst.components.health:IsDead() or inst.sg:HasStateTag("dead") then
			return
		end
		if inst.sg:HasStateTag("screaming") then
			return
		end
		local target = inst.GetPursueTarget ~= nil and inst:GetPursueTarget() or inst._stalk_target
		if target == nil or not target:IsValid() then
			inst._wants_relocate = nil
			return
		end
		if not inst.sg:HasStateTag("busy") then
			inst._wants_relocate = nil
			inst.sg:GoToState("stalk_relocate_out")
		else
			inst._wants_relocate = true
		end
	end),

	EventHandler("ms_screamer_screambreak", function(inst, data)
		if inst.sg:HasStateTag("screaming") and not inst.components.health:IsDead() then
			inst.sg:GoToState("scream_breakoff")
		end
	end),

	EventHandler("ms_screamer_eat", function(inst, data)
		if not (inst.sg:HasStateTag("busy") or inst.components.health:IsDead()) then
			local target = data ~= nil and data.target or nil
			if target ~= nil and target:IsValid() then
				inst.sg:GoToState("eat_pre", target)
			end
		end
	end),

	EventHandler("ms_screamer_despawn", function(inst)
		if inst.components.health:IsDead() or inst.sg:HasStateTag("dead") then
			return
		end
		if not inst.sg:HasStateTag("leaving") then
			inst.sg:GoToState("leave")
		end
	end),

	-- 胜利笑：busy 时由 prefab 置 _wants_victory_laugh，idle/periodic 再进
	EventHandler("ms_screamer_victory", function(inst)
		if inst.components.health:IsDead() or inst.sg:HasStateTag("dead") then
			return
		end
		if not inst.sg:HasStateTag("busy") then
			inst._wants_victory_laugh = false
			inst.sg:GoToState("laugh_pre", true)
		end
	end),
}

--------------------------------------------------------------------------

local states =
{
	--------------------------------------------------------------------------
	-- 出现 / 消失
	--------------------------------------------------------------------------
	State{
		name = "appear",
		tags = { "busy", "noattack", "nointerrupt" },

		onenter = function(inst)
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_jumpscream")
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("appear")
			inst.components.health:SetInvincible(true)
		end,

		onupdate = function(inst)
      
			if not inst._stalking then
				return
			end
			local target = inst._stalk_target
			if target ~= nil and target:IsValid() then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			inst.components.health:SetInvincible(false)
		end,
	},

	-- 离开：播 disappear 后移除（天亮、脱战、目标失效）
	State{
		name = "leave",
		tags = { "busy", "noattack", "nointerrupt", "leaving" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.components.combat:DropTarget()
			inst._stalking = false
			inst._stalk_target = nil
			inst._wants_despawn = false
			inst._wants_relocate = nil
			inst._engaged = false
			-- 远距 leave 时保持清醒，避免 disappear 卡在 EntitySleep
			inst.entity:SetCanSleep(false)
			inst._pursue_can_sleep = false
			inst.AnimState:PlayAnimation("disappear")
			inst.components.health:SetInvincible(true)
			inst.persists = false
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("dontstarve/creatures/together/stalker/disappear")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst:Remove()
				end
			end),
		},
	},

	-- 注视/交战追击瞬移：disappear → 落到目标附近 → appear
	State{
		name = "stalk_relocate_out",
		tags = { "busy", "noattack", "nointerrupt", "stalking" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("disappear")
			inst.components.health:SetInvincible(true)
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("dontstarve/creatures/together/stalker/disappear")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if not inst.AnimState:AnimDone() then
					return
				end
				-- 瞬移时再取落点：坠落落地后目标坐标才准确
				local target = inst.GetPursueTarget ~= nil and inst:GetPursueTarget() or inst._stalk_target
				local pos = inst.GetStalkRelocatePos ~= nil and inst:GetStalkRelocatePos(target) or nil
				if pos ~= nil then
					inst.Physics:Teleport(pos.x, 0, pos.z)
					if target ~= nil and target:IsValid() then
						inst:ForceFacePoint(target.Transform:GetWorldPosition())
					end
					inst.sg.statemem.keep_invincible = true
					inst.sg:GoToState("stalk_relocate_in")
				elseif inst._stalking then
					inst.sg:GoToState("leave")
				else
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			if not inst.sg.statemem.keep_invincible then
				inst.components.health:SetInvincible(false)
			end
		end,
	},

	State{
		name = "stalk_relocate_in",
		tags = { "busy", "noattack", "nointerrupt", "stalking" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("appear")
			inst.components.health:SetInvincible(true)
		end,

		onupdate = function(inst)
			local target = inst.GetPursueTarget ~= nil and inst:GetPursueTarget() or inst._stalk_target
			if target ~= nil and target:IsValid() then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_portal")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					-- 交战跨层落地后重挂仇恨，避免瞬移间隙丢目标
					if not inst._stalking and inst.components.combat ~= nil then
						local target = inst.GetPursueTarget ~= nil and inst:GetPursueTarget() or nil
						if target ~= nil and target:IsValid() and inst.components.combat.target ~= target then
							inst.components.combat:SetTarget(target)
						end
					end
					inst.sg:GoToState("idle", "idolidle")
				end
			end),
		},

		onexit = function(inst)
			inst.components.health:SetInvincible(false)
		end,
	},

	--------------------------------------------------------------------------
	-- 瞬移闪烁：锁点刷预警 → disappear → 落到锁点 → appearbig 击飞
	--------------------------------------------------------------------------
	State{
		name = "blink_out",
		tags = { "busy", "attack", "noattack", "nointerrupt", "blinking" },

		onenter = function(inst, target)
			inst.components.locomotor:Stop()
			inst.components.combat:StartAttack()
			inst.sg.statemem.target = target

			-- 开始时锁死落点，不再追玩家当前位置
			local pos = (target ~= nil and target:IsValid()) and GetBlinkLandingPos(target) or inst:GetPosition()
			inst.sg.statemem.blink_pos = pos
			SpawnBlinkWarning(inst, pos)

			inst.AnimState:PlayAnimation("disappear")
			inst.components.health:SetInvincible(true)
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("dontstarve/creatures/together/stalker/disappear")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if not inst.AnimState:AnimDone() then
					return
				end

				local pos = inst.sg.statemem.blink_pos
				if pos ~= nil then
					inst.Physics:Teleport(pos.x, 0, pos.z)
					local target = inst.sg.statemem.target
					if target ~= nil and target:IsValid() then
						inst:ForceFacePoint(target.Transform:GetWorldPosition())
					end
					inst.sg.statemem.keep_invincible = true
					inst.sg.statemem.keep_blink = true
					inst.sg:GoToState("blink_in", {
						target = target,
						blink_pos = pos,
						blink_fx = inst.sg.statemem.blink_fx,
					})
				else
					ClearBlinkWarning(inst)
					inst.components.timer:StopTimer("small_special_cd")
					inst.components.timer:StartTimer("small_special_cd", GetCDSmall(inst))
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			if not inst.sg.statemem.keep_invincible then
				inst.components.health:SetInvincible(false)
			end
			-- 未成功转入 blink_in 时清掉预警
			if not inst.sg.statemem.keep_blink then
				ClearBlinkWarning(inst)
			end
		end,
	},

	State{
		name = "blink_in",
		tags = { "busy", "attack", "noattack", "nointerrupt", "blinking" },

		onenter = function(inst, data)
			inst.components.locomotor:Stop()
			if data ~= nil then
				inst.sg.statemem.target = data.target
				inst.sg.statemem.blink_pos = data.blink_pos
				inst.sg.statemem.blink_fx = data.blink_fx
			end
			inst.AnimState:PlayAnimation("appearbig")
			inst.components.health:SetInvincible(true)
			inst.DynamicShadow:Enable(true)
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_portal")
			end),
      FrameEvent(2, DoBlinkImpact),
			-- 落地冲击略往后挪，给预警后的走位时间
      -- This is way to much time and it looks way off.
			--FrameEvent(16, DoBlinkImpact),
			FrameEvent(22, function(inst)
				inst.sg:RemoveStateTag("noattack")
				inst.components.health:SetInvincible(false)
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.components.timer:StopTimer("small_special_cd")
					inst.components.timer:StartTimer("small_special_cd", GetCDSmall(inst))
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			ClearBlinkWarning(inst)
			inst.components.health:SetInvincible(false)
			if not inst.components.timer:TimerExists("small_special_cd") then
				inst.components.timer:StartTimer("small_special_cd", GetCDSmall(inst))
			end
		end,
	},

	--------------------------------------------------------------------------
	-- Idle
	--------------------------------------------------------------------------
	State{
		name = "idle",
		tags = { "idle", "canrotate" },

		onenter = function(inst, playanim)
			inst.components.locomotor:Stop()

			-- 跨层排队优先于注视 idle / 胜利笑：攻击或 appear 结束后追上掉崖目标
			if inst._wants_relocate then
				local target = inst.GetPursueTarget ~= nil and inst:GetPursueTarget() or inst._stalk_target
				if target ~= nil and target:IsValid() then
					inst._wants_relocate = nil
					inst.sg:GoToState("stalk_relocate_out")
					return
				end
				inst._wants_relocate = nil
			end

			-- 注视态只播 idolidle；朝向由 onupdate ForceFacePoint 持续跟随（同 kiki 泡澡盯人）
			if inst._stalking then
				inst.AnimState:PlayAnimation("idolidle", true)
				inst.sg:SetTimeout(GetRandomMinMax(2.5, 5))
				return
			end

			-- 胜利笑优先；笑完后闲逛，天亮再 leave
			if inst._wants_victory_laugh then
				inst._wants_victory_laugh = false
				inst.sg:GoToState("laugh_pre", true)
				return
			end

			-- 附近有骷髅且缺血 → 进食
			if inst.FindSkeleton ~= nil then
				local skel = inst:FindSkeleton()
				if skel ~= nil and inst:IsNear(skel, TUNING.MOUNTAIN_SCREAMER.EAT_DIST) then
					inst.sg:GoToState("eat_pre", skel)
					return
				end
			end

			local anim = playanim or ChooseIdleAnim(inst)
			inst.AnimState:PlayAnimation(anim, true)
			inst.sg:SetTimeout(GetRandomMinMax(2.5, 5))
		end,

		onupdate = function(inst)
			if not inst._stalking then
				return
			end
			local target = inst._stalk_target
			if target ~= nil and target:IsValid() then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
      end
		end,

		ontimeout = function(inst)
			inst.sg:GoToState("idle")
		end,
	},

	--------------------------------------------------------------------------
	-- 攻击 / 受击 / 死亡
	--------------------------------------------------------------------------
	State{
		name = "attack",
		tags = { "attack", "busy" },

		onenter = function(inst, target)
			inst.components.locomotor:Stop()
			inst.components.combat:StartAttack()
			if target ~= nil and target:IsValid() then
				inst.sg.statemem.target = target
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
			inst.AnimState:PlayAnimation("atk_Rhand")
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_whoosh")
		end,

		timeline =
		{
      FrameEvent(20, function(inst)
				-- 官方单目标：打中才 PushEvent("knockback")
        -- Updating this to be half-circle
        DoAttack(inst, 210, true)
			end),
			FrameEvent(30, function(inst)
				inst.sg:AddStateTag("caninterrupt")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},
  
	State{
		name = "hit",
		tags = { "hit", "busy" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("hit")
			CommonHandlers.UpdateHitRecoveryDelay(inst)
		end,

		timeline =
		{
			FrameEvent(10, function(inst)
				inst.sg:AddStateTag("caninterrupt")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},

	State{
		name = "death",
		tags = { "busy", "dead" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("death")
			RemovePhysicsColliders(inst)
			inst.components.lootdropper:DropLoot(inst:GetPosition())
			inst.persists = false
      if TheWorld.components.mountainscreamerspawner then
        TheWorld.components.mountainscreamerspawner:OnScreamerDefeated()
      end
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
          -- Animation is offcenter, i can not just drop loot. 
          inst.OnRemove = function(inst)
            local x,y,z = inst.Transform:GetWorldPosition()
            local head = SpawnPrefab("screamerhat")
            head.Transform:SetPosition(x,y,z)
          end
          inst:AddComponent("pickable")
          inst.components.pickable:SetUp("screamerhat")
          inst.components.pickable.remove_when_picked = true
      
					inst.DynamicShadow:Enable(false)
				end
			end),
		},
	},

	--------------------------------------------------------------------------
	-- 嘲讽 / 大笑
	--------------------------------------------------------------------------
	-- 仅开战切入（EngageFromStalk）；战斗中不重复嘲讽
	State{
		name = "taunt",
		tags = { "busy" },

		onenter = function(inst)
			inst._just_engaged_from_stalk = nil
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("taunt")
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_whoosh")
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},

	-- data/victory=true：战斗胜利笑（略长）；播完后闲逛等天亮
	State{
		name = "laugh_pre",
		tags = { "busy", "laughing" },

		onenter = function(inst, victory)
			inst.components.locomotor:Stop()
			inst.sg.statemem.victory = victory == true
			inst._wants_victory_laugh = false
			inst.AnimState:PlayAnimation("laugh_pre")
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("laugh_loop", inst.sg.statemem.victory)
				end
			end),
		},
	},

	State{
		name = "laugh_loop",
		tags = { "busy", "laughing" },

		onenter = function(inst, victory)
			inst.sg.statemem.victory = victory == true
			inst.AnimState:PlayAnimation("laugh_loop", true)
			inst.sg.statemem.loops = victory and 2 or math.random(1, 2)
			inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength() * inst.sg.statemem.loops)
		end,

		ontimeout = function(inst)
			inst.sg:GoToState("laugh_pst", inst.sg.statemem.victory)
		end,
	},

	State{
		name = "laugh_pst",
		tags = { "busy", "laughing" },

		onenter = function(inst, victory)
			inst.sg.statemem.victory = victory == true
			inst.AnimState:PlayAnimation("laugh_pst")
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					-- 白天击杀：笑完再离开；夜晚：闲逛等天亮
					if inst.sg.statemem.victory and inst._leave_after_victory_laugh then
						inst._leave_after_victory_laugh = nil
						inst.sg:GoToState("leave")
					else
						inst.sg:GoToState("idle")
					end
				end
			end),
		},
	},

	--------------------------------------------------------------------------
	-- 尖啸（仅铝器右键砸脸投掷可打断）
	--------------------------------------------------------------------------
	State{
		name = "scream_pre",
		tags = { "busy", "screaming", "caninterrupt" },

		onenter = function(inst, target)
			inst.components.locomotor:Stop()
			inst.components.combat:StartAttack()
			if target ~= nil and target:IsValid() then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
			inst.AnimState:PlayAnimation("scream_pre")
      -- To prevent them being called immediatly after a big attack
      inst.components.timer:StopTimer("small_special_cd")
		end,

		timeline =
		{
			FrameEvent(5, function(inst)
				inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_scream", "scream")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("scream_loop")
				end
			end),
		},
	},

	State{
		name = "scream_loop",
		tags = { "busy", "screaming", "caninterrupt" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("scream_loop", true)
			inst.sg:SetTimeout(TUNING.MOUNTAIN_SCREAMER.SCREAM_DURATION)
			inst.sg.statemem.scream_affected = {}
			inst.sg.statemem.next_drain = GetTime()
			-- 延迟织影恐惧，留给玩家投掷铝器打断
			ScheduleScreamFear(inst)
			DoScreamDrain(inst)
      inst.ranged_detect = TUNING.MOUNTAIN_SCREAMER.SCREAM_RANGE

		end,

		onupdate = function(inst)
			local now = GetTime()
			if now >= inst.sg.statemem.next_drain then
				inst.sg.statemem.next_drain = now + TUNING.MOUNTAIN_SCREAMER.SCREAM_DRAIN_PERIOD
				DoScreamDrain(inst)
			end
		end,

		ontimeout = function(inst)
			inst.sg:GoToState("scream_pst")
      inst:DoTaskInTime(4, function(inst) inst.ranged_detect = TUNING.MOUNTAIN_SCREAMER.RANGED_RETALIATION_RANGE end)
		end,

  
		onexit = function(inst)
			CancelPendingScreamFear(inst)
			ClearScreamAffected(inst)
		end,
	},

	State{
		name = "scream_pst",
		tags = { "busy" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("scream_pst")
			inst.components.timer:StopTimer("big_special_cd")
			inst.components.timer:StartTimer("big_special_cd", GetCDBig(inst))
      inst.components.timer:ResumeTimer("small_special_cd")
      
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},

	State{
		name = "scream_breakoff",
		tags = { "busy", "hit" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("scream_breakoff")
			inst.components.timer:StopTimer("big_special_cd")
			inst.components.timer:StartTimer("big_special_cd", GetCDBig(inst))
      inst.components.timer:ResumeTimer("small_special_cd")
			CommonHandlers.UpdateHitRecoveryDelay(inst)
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},

	--------------------------------------------------------------------------
	-- 进食骷髅：只播一段进食动画（eat_pre/eat_loop 各自都像咬一口，不能串联）
	--------------------------------------------------------------------------
	State{
		name = "eat_pre",
		tags = { "busy", "eating" },

		onenter = function(inst, target)
			inst.components.locomotor:Stop()
			inst.sg.statemem.target = target
			if target ~= nil and target:IsValid() then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
			-- 只用 eat_loop 播一次；再播 eat_pre 会看起来吃了两口
			inst.AnimState:PlayAnimation("eat_loop")
		end,

		timeline =
		{
      FrameEvent(2, function(inst)
        inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_chew")
      end),
			FrameEvent(8, function(inst)
				local target = inst.sg.statemem.target
				if target ~= nil and target:IsValid() and not target:IsInLimbo() then
					target:Remove()
					inst.sg.statemem.target = nil
					inst.sg.statemem.ate = true
					inst.components.health:DoDelta(TUNING.MOUNTAIN_SCREAMER.EAT_HEAL, false, "mountain_screamer_eat")
				end
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("eat_pst", inst.sg.statemem.ate)
				end
			end),
		},
	},

	State{
		name = "eat_pst",
		tags = { "busy" },

		onenter = function(inst, ate)
			inst.AnimState:PlayAnimation("eat_pst")
			inst.sg.statemem.ate = ate
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
	},
  
  State{
		name = "cast_rancor",
		tags = { "busy" },

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("taunt")
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_rancor")
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
          local random_angle = math.random(0, 30)
					for i=1, 4 do
            local x,y,z = inst.Transform:GetWorldPosition()
            local rancor = SpawnPrefab("mountain_screamer_rancor")
            rancor.Transform:SetPosition(x + 3*math.cos(math.rad(i*90 + random_angle)), 0, z - 3*math.sin(math.rad(i*90 + random_angle)))
            rancor.Transform:SetRotation(i*90+random_angle)
            rancor.target = inst.components.combat.target
          end
          inst.components.timer:StopTimer("small_special_cd")
          inst.components.timer:StartTimer("small_special_cd", GetCDSmall(inst))
          if not inst.components.timer:TimerExists("big_special_cd") then
            inst.components.timer:StartTimer("big_special_cd", GetCDBig(inst))
          end
          inst.sg:GoToState("idle")
				end
			end),
		},
	},
  State{
		name = "cast_whirlpool",
		tags = { "busy", "whirlpool", "donotdespawnpls"},

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("disappear")
      inst.components.timer:StopTimer("small_special_cd")
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("dontstarve/creatures/together/stalker/disappear")
			end),
		},

  events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
          local x,y,z = inst.Transform:GetWorldPosition()
          local whirlpool = SpawnPrefab("mountain_screamer_whirlpool")
          whirlpool.Transform:SetPosition(x, 0, z)
          whirlpool.screamer = inst
          whirlpool.screamer.devoured_inst = {}
				end
			end),
      EventHandler("whirlpool_end", function(inst)
        if inst.devoured_inst then
          for k,v in pairs(inst.devoured_inst) do
            if v ~= nil and v:IsValid() then
              if v:HasTag("player") then
                inst.components.combat:DoAttack(v)
                inst.components.combat:DoAttack(v)
                v:PushEvent("knockback", { knocker = inst, radius = TUNING.MOUNTAIN_SCREAMER.WHIRLPOOL_RADIUS, strengthmult = TUNING.MOUNTAIN_SCREAMER.WHIRLPOOL_KNOCKBACK, forcelanded = true })
              end
            end
          end
        end
        inst.sg:GoToState("reappear") 
      end)
		},
	},
  State{
		name = "reappear",
		tags = { "busy", "attack", "noattack", "nointerrupt"},

		onenter = function(inst, data)
			inst.components.locomotor:Stop()
			inst.AnimState:PlayAnimation("appearbig")
			inst.DynamicShadow:Enable(true)
		end,

		timeline =
		{
			FrameEvent(1, function(inst)
				inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_portal")
			end),
			FrameEvent(22, function(inst)
				inst.sg:RemoveStateTag("noattack")
				inst.components.health:SetInvincible(false)
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.components.timer:StopTimer("big_special_cd")
          inst.components.timer:StopTimer("ranged_retaliation_cd")
          inst.components.timer:StartTimer("ranged_retaliation_cd", TUNING.MOUNTAIN_SCREAMER.RANGED_RETALIATION_WHIRLPOOL_CD)
          inst.components.timer:StartTimer("big_special_cd", GetCDBig(inst))
          inst.components.timer:ResumeTimer("small_special_cd")
					inst.sg:GoToState("idle")
				end
			end),
		},

		onexit = function(inst)
			inst.components.health:SetInvincible(false)
		end,
	},
  
  -- Tau: Logic is: run away from first to hits, then run into the screamer to dodge the third.
  State{ 
		name = "double_attack_attack",
		tags = { "attack", "busy" },

		onenter = function(inst, target)
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_attack")
			inst.components.locomotor:Stop()
			if target ~= nil and target:IsValid() then
				inst.sg.statemem.target = target
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
			inst.AnimState:PlayAnimation("atk_Rhand")
      inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 1.2)
      inst.components.locomotor:WalkForward(true)
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_whoosh")
		end,

		timeline =
		{
      FrameEvent(20, function(inst)
        DoAttack(inst, 210)
			end),
		},

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
          inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 1)
          inst.sg:GoToState("double_attack_dash", inst.sg.statemem.target)
        end
			end),
		},
	},
  State{ 
		name = "double_attack_dash",
		tags = { "attack", "busy" },

		onenter = function(inst, target)
			inst.components.locomotor:Stop()
			if target ~= nil and target:IsValid() then
				inst.sg.statemem.target = target
        inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
      inst.AnimState:HideSymbol("bone_block")
      inst.AnimState:PlayAnimation("atk_Rhand")
      inst.AnimState:SetTime(0.1)
      inst.components.locomotor:WalkForward(true)
      inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_whoosh")
      inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 10)
      
		end,

		timeline =
		{
      FrameEvent(10, function(inst)
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 3)  
        DoAttack(inst, 90, true, true, true) 
			end),
      FrameEvent(20, function(inst)
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 3)  
        DoAttack(inst, 140, true, true, true) 
			end),
      FrameEvent(32, function(inst)
        DoAttack(inst, 180, true, true, true)
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "tempdash", 1)
        inst.components.locomotor:Stop()    
        inst.AnimState:SetDeltaTimeMultiplier(1)
        inst.components.timer:StopTimer("small_special_cd")
        inst.components.timer:StartTimer("small_special_cd", GetCDSmall(inst))
        inst.components.combat:RestartCooldown()
        if inst.grabtarget then
          inst.sg:GoToState("grab_eat_pre")
        else
          inst.sg:GoToState("idle") 
        end
        
			end)
      
		},
	},
  State{
		name = "grab_eat_pre",
		tags = { "busy", "eating", "donotdespawnpls"},

		onenter = function(inst)
			inst.components.locomotor:Stop()
			inst.sg.statemem.target = inst.grabtarget
			inst.AnimState:PlayAnimation("eat_pre")
		end,

		events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("grab_eat_loop", inst.sg.statemem.ate)
				end
			end),
		},
	},

	State{
		name = "grab_eat_loop",
		tags = { "busy", "donotdespawnpls"},

		onenter = function(inst, ate)
      if inst.grabtarget then
        inst.grabtarget.AnimState:SetSortOrder(2)
			end
      inst.AnimState:PlayAnimation("eat_loop", true)
		end,

    timeline =
		{
      FrameEvent(2, function(inst)
        if inst.grabtarget:IsValid() and not inst.grabtarget.components.health:IsDead() then
          inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_chew")
          DoHurtSound(inst.grabtarget)
          inst.grabtarget.components.health:DoDelta(-TUNING.MOUNTAIN_SCREAMER.DAMAGE_CHOMP * require("ms_blowdart_common").GetDamageMultiplier(inst))
          inst.components.health:DoDelta(TUNING.MOUNTAIN_SCREAMER.EAT_HEAL_SMALL)
        end
      end),
      FrameEvent(53, function(inst)
        if inst.grabtarget:IsValid() and not inst.grabtarget.components.health:IsDead() then 
          inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_chew")
          DoHurtSound(inst.grabtarget)
          inst.grabtarget.components.health:DoDelta(-TUNING.MOUNTAIN_SCREAMER.DAMAGE_CHOMP * require("ms_blowdart_common").GetDamageMultiplier(inst))
          inst.components.health:DoDelta(TUNING.MOUNTAIN_SCREAMER.EAT_HEAL_SMALL)
        end
      end),
      FrameEvent(102, function(inst)
        if inst.grabtarget:IsValid() and not inst.grabtarget.components.health:IsDead() then
          inst.SoundEmitter:PlaySound("ms_sfx/ms_fx/screamer_chew")
          inst.grabtarget.components.health:DoDelta(-TUNING.MOUNTAIN_SCREAMER.DAMAGE_CHOMP * require("ms_blowdart_common").GetDamageMultiplier(inst))
          inst.components.health:DoDelta(TUNING.MOUNTAIN_SCREAMER.EAT_HEAL_SMALL)
          DoHurtSound(inst.grabtarget)      
          if inst.grabtarget:HasTag("player") then
            inst.grabtarget.sg:GoToState("knockback", {
              knocker = inst,
              radius = TUNING.MOUNTAIN_SCREAMER.ATTACK_RANGE,
              strengthmult = TUNING.MOUNTAIN_SCREAMER.ATTACK_KNOCKBACK_STRENGTH,
              forcelanded = false,
            })
          else
            inst.grabtarget.Follower:StopFollowing()
            inst.grabtarget.components.health:Kill()
          end
          inst.grabtarget.AnimState:SetSortOrder(0)
        end
        inst.grabtarget = nil
        inst.sg:GoToState("grab_eat_pst")
        
			end),
    },
  },
	State{
		name = "grab_eat_pst",
		tags = { "busy", "donotdespawnpls"},
		onenter = function(inst, ate)
			inst.AnimState:PlayAnimation("eat_pst")
		end,
    events =
		{
			EventHandler("animover", function(inst)
				if inst.AnimState:AnimDone() then
					inst.sg:GoToState("idle")
				end
			end),
		},
  }
}

CommonStates.AddWalkStates(states)
CommonStates.AddSinkAndWashAshoreStates(states, { washashore = "hit" })
CommonStates.AddVoidFallStates(states, { voiddrop = "hit" })

return StateGraph("mountain_screamer", states, events, "appear")
