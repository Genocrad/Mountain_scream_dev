local WALK_SPEED = 4
local RUN_SPEED = 7

require("stategraphs/commonstates")

local actionhandlers =
{
    ActionHandler(ACTIONS.EAT, "eat"),
}

local events=
{
    CommonHandlers.OnSleep(),
    CommonHandlers.OnFreeze(),
	CommonHandlers.OnElectrocute(),
    CommonHandlers.OnAttacked(),
    CommonHandlers.OnDeath(),
    CommonHandlers.OnLocomote(true, true),
    EventHandler("timerdone", function(inst, data)
				if data ~= nil and data.name == "start_charge" and not inst.sg:HasStateTag("shock_charge") then
					inst.sg:GoToState("shock_charge")
          inst:StartConnecting()
				end
      end),
	-- Corpse handlers
	CommonHandlers.OnCorpseChomped(),
}

local states=
{
    State{
        name = "idle",
        tags = {"idle", "canrotate"},
        onenter = function(inst, playanim)
            inst.Physics:Stop()
            if playanim then
                inst.AnimState:PlayAnimation(playanim)
            else	
	            inst.AnimState:PlayAnimation("idle")
			end
        end,

        events =
        {
            EventHandler("animover", function(inst) inst.sg:GoToState("idle") end),
        },
    },

    State{
        name = "eat",
		tabs = {"canrotate"},

        onenter = function(inst)
            inst.Physics:Stop()
            inst.AnimState:PlayAnimation("idle3", false)
            inst.AnimState:PushAnimation("eat", false)
        end,

        events=
        {
            EventHandler("animqueueover", function(inst) 
				if math.random() < 0.125 then
					inst:PerformBufferedAction() 
					inst.sg:GoToState("idle") 
				else
					inst:ClearBufferedAction()
					inst.sg:GoToState("idle") 
				end

			end),
        },
    },

    State{
        name = "death",
        tags = {"busy"},

        onenter = function(inst)
            inst.Physics:Stop()
            RemovePhysicsColliders(inst)
			inst.Light:Enable(false)

            inst.AnimState:PlayAnimation("death")
            inst.SoundEmitter:PlaySound("monkeyisland/lightcrab/death")
            inst:DropDeathLoot()
        end,

        events =
        {
            CommonHandlers.OnCorpseDeathAnimOver(),
        },
    },

    State{
        name = "hit",
        tags = {"busy"},

        onenter = function(inst)
            inst.Physics:Stop()
            inst.AnimState:PlayAnimation("hit")
            inst.SoundEmitter:PlaySound("monkeyisland/lightcrab/hit")
        end,

        events=
        {
            EventHandler("animover", function(inst) inst.sg:GoToState("idle") end ),
        },
    },
    State{
        name = "shock_charge",
        tags = {"busy", "shock_charge"},

        onenter = function(inst)
            inst.Physics:Stop()
            inst.AnimState:PlayAnimation("charge_pre")
            inst.AnimState:PushAnimation("charge", true)
            if inst.components.timer and not inst.components.timer:TimerExists("start_charge") then
              inst.components.timer:StartTimer("start_charge", TUNING.MS_CRYSTAL_SHOCKER.SHOCKER_START_TIMER + math.random() * 2)
            end
            --inst.SoundEmitter:PlaySound("monkeyisland/lightcrab/hit")
        end,
        
        
    },

}

--These sound loops start instantly, but use a delayed task to stop, so that we can request to "stop" the
--sound when exiting any of these states, without causing the loop to restart if we immediately re-enter
--another state that wants to play the same sound again.
local function StartSoundLoop(inst, soundpath, soundname)
    local taskname = soundname.."_task"
    if inst.sg.statemem[taskname] ~= nil then
        inst.sg.statemem[taskname]:Cancel()
        inst.sg.statemem[taskname] = nil
    end
    if not inst.SoundEmitter:PlayingSound(soundname) then
        inst.SoundEmitter:PlaySound(soundpath, soundname)
    end
end

local function _DoStopSoundLoop(inst, soundname, taskname)
    inst.sg.statemem[taskname] = nil
    inst.SoundEmitter:KillSound(soundname)
end

local function StopSoundLoop(inst, soundname)
    local taskname = soundname.."_task"
    if inst.sg.statemem[taskname] == nil and inst.SoundEmitter:PlayingSound(soundname) then
        inst.sg.statemem[taskname] = inst:DoTaskInTime(0, _DoStopSoundLoop, soundname, taskname)
    end
end

local function StartWalkSound(inst)
    StartSoundLoop(inst, "monkeyisland/lightcrab/walk", "walk_loop")
end

local function StopWalkSound(inst)
    StopSoundLoop(inst, "walk_loop")
end

local function StartRunSound(inst)
    StartSoundLoop(inst, "monkeyisland/lightcrab/run", "run_loop")
end

local function StopRunSound(inst)
    StopSoundLoop(inst, "run_loop")
end

CommonStates.AddWalkStates(states,
nil, nil, nil, nil,
{
    startonenter = StartWalkSound,
    startonexit = StopWalkSound,

    walkonenter = StartWalkSound,
    walkonexit = StopWalkSound,

    endonenter = StartWalkSound,
    endonexit = StopWalkSound,
})
CommonStates.AddRunStates(states,
nil, {startrun = "walk_pre", run = "walk_loop", stoprun = "walk_pst"}, true, nil,
{
    startonenter = StartRunSound,
    startonexit = StopRunSound,

    runonenter = StartRunSound,
    runonexit = StopRunSound,

    endonenter = StartRunSound,
    endonexit = StopRunSound,
})

CommonStates.AddSleepStates(states)
CommonStates.AddFrozenStates(states)
CommonStates.AddElectrocuteStates(states)

CommonStates.AddInitState(states, "idle")
CommonStates.AddCorpseStates(states)

return StateGraph("ms_crystal_shocker", states, events, "init", actionhandlers)
