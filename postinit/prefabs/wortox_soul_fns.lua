local UpvalueHacker = require("tools/upvaluehacker")
local fns = require("prefabs/wortox_soul_common")

local ENV = env
GLOBAL.setfenv(1, GLOBAL)

local old_DoHeal = fns.DoHeal

local function DoHeal(inst)
  if TheWorld.components.mountainscreamerspawner then
    local screamer = TheWorld.components.mountainscreamerspawner:GetScreamer()
    if screamer then
      if screamer._enraged and screamer:GetDistanceSqToInst(inst) < TUNING.MOUNTAIN_SCREAMER.BLINK_RANGE * TUNING.MOUNTAIN_SCREAMER.BLINK_RANGE then
        local amt = math.max(TUNING.WORTOX_SOULHEAL_MINIMUM_HEAL, (TUNING.HEALING_MED * (inst.soul_heal_premult or 1)) * (inst.soul_heal_mult or 1))
        screamer.components.health:DoDelta(amt)
        local fx = SpawnPrefab("wortox_soul_heal_fx")
        --fx.entity:AddFollower():FollowSymbol(screamer.GUID, screamer.components.combat.hiteffectsymbol, 0, -50, 0)
        local x,y,z = screamer.Transform:GetWorldPosition()
        fx.Transform:SetScale(2.5,2.5,2.5)
        fx.Transform:SetPosition(x,y+5,z)
        fx:Setup(screamer)
        return
      end
    end
  end
  old_DoHeal(inst)
end

fns.DoHeal = DoHeal
