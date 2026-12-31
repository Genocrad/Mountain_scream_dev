local Common = {}

Common.POISON = "ms_dart_poison"
Common.WEAKNESS = "ms_dart_weakness"
Common.POISON_DURATION = 40
Common.POISON_DAMAGE = 3
Common.WEAKNESS_DURATION = 60
Common.WEAKNESS_MULTIPLIER = 0.6
Common.FUNGUS_WEAKNESS = "ms_bracket_fungus_weakness"

function Common.GetDamageMultiplier(attacker)
	local mult = 1
	if attacker ~= nil and attacker:IsValid() then
		if attacker:HasTag(Common.WEAKNESS) then
			mult = Common.WEAKNESS_MULTIPLIER
		end
		-- Set by the bracket fungus debuff; stacks multiplicatively.
		if attacker._ms_fungus_damage_mult ~= nil then
			mult = mult * attacker._ms_fungus_damage_mult
		end
	end
	return mult
end

return Common
