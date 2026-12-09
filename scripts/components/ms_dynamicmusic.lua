
--------------------------------------------------------------------------
--[[ DynamicMusic class definition ]]
--------------------------------------------------------------------------

return Class(function(self, inst)

--------------------------------------------------------------------------
--[[ Constants ]]
--------------------------------------------------------------------------

local TRIGGERED_DANGER_MUSIC =
{
  ms_golem = {
    "ms_sfx/ms_music/boss_music"
  },
  ms_screamer = {
    "ms_sfx/ms_music/screamer_music"
  },
}


local BUSYTHEMES = {
    FOREST = 1,
    CAVE = 2,
    RUINS = 3,
    OCEAN = 4,
    LUNARISLAND = 5,
    FEAST = 6,
    RACE = 7,
    TRAINING = 8,
    HERMIT = 9,
    FARMING = 10,
	CARNIVAL_AMBIENT = 11,
	CARNIVAL_MINIGAME = 12,
    STAGEPLAY_HAPPY = 13,
    STAGEPLAY_MYSTERIOUS = 14,
    STAGEPLAY_DRAMATIC = 15,
    PILLOWFIGHT = 16,
    RIDEOFTHEVALKYRIE = 17,
    BOATRACE = 18,
	BALATRO = 19,
    STAGEPLAY_CONFESSION = 20,
}

--------------------------------------------------------------------------
--[[ Member variables ]]
--------------------------------------------------------------------------

--Public
self.inst = inst

--Private
local _iscave = inst:HasTag("cave")
local _isenabled = true
local _busytask = nil
local _dangertask = nil
local _pirates_near = nil
local _triggeredlevel = nil
local _isday = nil
local _isbusyruins = nil
local _busytheme = nil
local _extendtime = nil
local _soundemitter = nil
local _activatedplayer = nil --cached for activation/deactivation only, NOT for logic use
local _hasinspirationbuff = nil


--------------------------------------------------------------------------
--[[ Private member functions ]]
--------------------------------------------------------------------------

local function MS_StopBusy(inst, istimeout)
    if _busytask ~= nil then
        if not istimeout then
            _busytask:Cancel()
        elseif _extendtime > 0 then
            local time = GetTime()
            if time < _extendtime then
                _busytask = inst:DoTaskInTime(_extendtime - time, MS_StopBusy, true)
                _extendtime = 0
                return
            end
        end
    _soundemitter:SetParameter("busy", "intensity", 0)
		
    _busytask = nil
    _extendtime = 0
  end
end

local function MS_StartBusy(player)
    if not (_iscave or _isday) then
        return
    elseif _busytask ~= nil then
        _extendtime = GetTime() + 15
    elseif _dangertask == nil and (_extendtime == 0 or GetTime() >= _extendtime) and _isenabled then

      if _busytheme ~= BUSYTHEMES.FOREST then
        _soundemitter:KillSound("busy")
        _soundemitter:PlaySound("dontstarve/music/music_work_winter", "busy")
      end
      
      _busytheme = BUSYTHEMES.FOREST
          
      _soundemitter:SetParameter("busy", "intensity", 1)
      _busytask = inst:DoTaskInTime(15, MS_StopBusy, true)
      _extendtime = 0
    end
end

local function MS_StartBusyTheme(player, theme, sound, duration, extendtime)
    if _dangertask == nil and (_busytheme ~= theme or _extendtime == 0 or GetTime() >= _extendtime) and _isenabled then
        if _busytask then
            _busytask:Cancel()
            _busytask = nil
        end
        if _busytheme ~= theme then
            _soundemitter:KillSound("busy")
            _soundemitter:PlaySound(sound, "busy")
	        _busytheme = theme
        end

        _soundemitter:SetParameter("busy", "intensity", 1)
        _busytask = inst:DoTaskInTime(duration, MS_StopBusy, true)
        _extendtime = extendtime or 0
    end
end

local function ExtendBusy()
    if _busytask ~= nil then
        _extendtime = math.max(_extendtime, GetTime() + 10)
    end
end

local function MS_StopDanger(inst, istimeout)
    if _dangertask ~= nil then
        if not istimeout then
            _dangertask:Cancel()
        elseif _extendtime > 0 then
            local time = GetTime()
            if time < _extendtime then
                _dangertask = inst:DoTaskInTime(_extendtime - time, MS_StopDanger, true)
                _extendtime = 0
                return
            end
        end
        _dangertask = nil
        _triggeredlevel = nil
        _extendtime = 0
        _soundemitter:KillSound("danger")
    end
end

local EPIC_TAGS = { "epic" }
local NO_EPIC_TAGS = { "noepicmusic" }
local function MS_StartDanger(player)

    if _dangertask ~= nil then
        _extendtime = GetTime() + 10
    elseif _isenabled then
        local x, y, z = player.Transform:GetWorldPosition()
        local epics = TheSim:FindEntities(x, y, z, 30, EPIC_TAGS, NO_EPIC_TAGS)
        MS_StopBusy()        
        _soundemitter:PlaySound(
            #epics > 0
            and "ms_sfx/ms_music/boss_music"
            or "dontstarve/music/music_danger_winter", "danger")
        _dangertask = inst:DoTaskInTime(10, MS_StopDanger, true)
        _triggeredlevel = nil
        _extendtime = 0

		if _hasinspirationbuff then
			_soundemitter:SetParameter("danger", "wathgrithr_intensity", _hasinspirationbuff)
		end
    end
end

local function StartTriggeredDanger(player, data)

    local level = math.max(1, math.floor(data ~= nil and data.level or 1))
    if _triggeredlevel == level then
        _extendtime = math.max(_extendtime, GetTime() + (data.duration or 10))
    elseif _isenabled then
        MS_StopBusy()
        MS_StopDanger()

        local music = data ~= nil and TRIGGERED_DANGER_MUSIC[data.name or "default"] or TRIGGERED_DANGER_MUSIC.default
        music = music[level] or music[1]
        if #music > 0 then
            _soundemitter:PlaySound(music, "danger")
            if _hasinspirationbuff then
                _soundemitter:SetParameter("danger", "wathgrithr_intensity", _hasinspirationbuff)
            end
        end

        _dangertask = inst:DoTaskInTime(data.duration or 10, MS_StopDanger, true)
        _triggeredlevel = level
        _extendtime = 0
    end
end

local function CheckAction(player)
    if player:HasTag("attack") then
        local target = player.replica.combat:GetTarget()
		if target and ShouldPlayDangerMusic(player, target) then
			MS_StartDanger(player)
			return
        end
    end
    if player:HasTag("working") then
        MS_StartBusy(player)
    end
end

local function Wx_CheckSpinAction(player, isattack)
	if isattack then
		MS_StartDanger(player)
	else
		MS_StartBusy(player)
	end
end

-- Keep NON_DANGER_TAGS in sync with player_classified NON_DANGER_TAGS
local NON_DANGER_TAGS = {"noepicmusic", "shadow", "shadowchesspiece", "smolder", "thorny", "nodangermusic"}
local function OnAttacked(player, data)
    if data ~= nil and
            --For a valid client side check, shadowattacker must be
            --false and not nil, pushed from player_classified
            (data.isattackedbydanger == true or
            --For a valid server side check, attacker must be non-nil
            (data.attacker ~= nil and
            not data.attacker:HasAnyTag(NON_DANGER_TAGS))) then

        MS_StartDanger(player)
    end
end

local function StartPlayerListeners(player)
    inst:ListenForEvent("buildsuccess", MS_StartBusy, player)
    inst:ListenForEvent("gotnewitem", ExtendBusy, player)
    inst:ListenForEvent("performaction", CheckAction, player)
    inst:ListenForEvent("attacked", OnAttacked, player)
    inst:ListenForEvent("triggeredevent", StartTriggeredDanger, player)
    inst:ListenForEvent("wx_performedspinaction", Wx_CheckSpinAction, player)
end

local function MS_StopPlayerListeners(player)
    inst:RemoveEventCallback("buildsuccess", MS_StartBusy, player)
    inst:RemoveEventCallback("gotnewitem", ExtendBusy, player)
    inst:RemoveEventCallback("performaction", CheckAction, player)
    inst:RemoveEventCallback("attacked", OnAttacked, player)
    inst:RemoveEventCallback("performaction", CheckAction, player)
    inst:RemoveEventCallback("wx_performedspinaction", Wx_CheckSpinAction, player)
end

local function OnPhase(inst, phase)
    _isday = (phase == "day") or (phase == "dusk") 
    if _dangertask ~= nil or not _isenabled then
        return
    end
    --Don't want to play overlapping stingers
    local time
    if _busytask == nil and _extendtime ~= 0 then
        time = GetTime()
        if time < _extendtime then
            return
        end
    end
    if phase == "day" then
        _soundemitter:PlaySound("dontstarve/music/music_dawn_stinger")
    elseif phase == "dusk" then
        _soundemitter:PlaySound("dontstarve/music/music_dusk_stinger")
    else
        return
    end
    MS_StopBusy()
    --Repurpose this as a delay before stingers or busy can start again
    _extendtime = (time or GetTime()) + 15
end

local function MS_StartSoundEmitter()
    if _soundemitter == nil then
        _soundemitter = TheFocalPoint.SoundEmitter
        _extendtime = 0
        _isday = inst.state.iscaveday
        inst:WatchWorldState("cavephase", OnPhase)
    end
end

local function MS_StopSoundEmitter()
  if _soundemitter ~= nil then
    MS_StopDanger()
    MS_StopBusy()
    _soundemitter:KillSound("busy")
    inst:StopWatchingWorldState("phase", OnPhase)
    _isday = nil
    _busytheme = nil
    _extendtime = nil
    _soundemitter = nil
    _hasinspirationbuff = nil
  end
end

--------------------------------------------------------------------------
--[[ Private event handlers ]]
--------------------------------------------------------------------------

local function OnPlayerActivated(inst, player)
  if not self.do_not_interfere then
    if _activatedplayer == player then
        return
    elseif _activatedplayer ~= nil and _activatedplayer.entity:IsValid() then
        MS_StopPlayerListeners(_activatedplayer)
    end
    _activatedplayer = player
    MS_StopSoundEmitter()
    MS_StartSoundEmitter()
    StartPlayerListeners(player)
  end
end

local function OnPlayerDeactivated(inst, player)
    MS_StopPlayerListeners(player)
    if player == _activatedplayer then
        _activatedplayer = nil
        MS_StopSoundEmitter()
    end
end

local function OnEnableDynamicMusic(inst, enable)
    if _isenabled ~= enable then
        if not enable and _soundemitter ~= nil then
            MS_StopDanger()
            MS_StopBusy()
            _soundemitter:KillSound("busy")
            _busytheme = nil
        end
        _isenabled = enable
    end
end

--------------------------------------------------------------------------
--[[ Initialization ]]
--------------------------------------------------------------------------



--Register events
inst:ListenForEvent("playeractivated", OnPlayerActivated)
inst:ListenForEvent("playerdeactivated", OnPlayerDeactivated)
inst:ListenForEvent("ms_enabledynamicmusic", OnEnableDynamicMusic)

--------------------------------------------------------------------------
--[[ End ]]
--------------------------------------------------------------------------

end)