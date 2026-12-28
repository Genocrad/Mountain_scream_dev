local Combat = require("components/combat")
local Common = require("ms_blowdart_common")

GLOBAL.setfenv(1, GLOBAL)

local old_CalcDamage = Combat.CalcDamage
local old_GetAttacked_Internal = Combat.GetAttacked_Internal

local function IsBrownDart(weapon)
	return weapon ~= nil and weapon.prefab == "ms_blowdart_brown"
end

local function ScaleSpDamage(spdamage, mult)
	if spdamage == nil or mult == 1 then
		return spdamage
	end
	local result = {}
	for k, v in pairs(spdamage) do
		result[k] = v * mult
	end
	return result
end

function Combat:CalcDamage(target, weapon, multiplier)
	if IsBrownDart(weapon) then
		return 0, nil
	end
	return old_CalcDamage(self, target, weapon, multiplier)
end

function Combat:GetAttacked_Internal(attacker, damage, weapon, stimuli, spdamage, from_doattack)
	if IsBrownDart(weapon) then
		damage = 0
		spdamage = nil
	elseif self.redirected_from == nil then
		-- Redirected damage was already reduced before being transferred.
		local mult = Common.GetDamageMultiplier(attacker)
		if mult == 1 and weapon == nil and attacker ~= nil and attacker:IsValid()
			and attacker.components.rider ~= nil and attacker.components.rider:IsRiding() then
			mult = Common.GetDamageMultiplier(attacker.components.rider:GetMount())
		end
		if mult ~= 1 then
			if damage ~= nil and damage > 0 then
				damage = damage * mult
			end
			spdamage = ScaleSpDamage(spdamage, mult)
		end
	end

	return old_GetAttacked_Internal(self, attacker, damage, weapon, stimuli, spdamage, from_doattack)
end
