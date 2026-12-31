local BUILDER_TAG = "mountain_science"
local CUBE_PREFAB = "mountain_transformation_cube"
local techtree = require("techtree")

-- Adding Tech for bone structures ig

AddRecipeFilter({
	name = "BONE_MOLDING",
	atlas = "images/inventoryimages/ms_crafticons.xml",
	image = "ms_bone_crafticon.tex",
	custom_pos = true,
})


RECIPETABS.BONE_MOLDING = { str = "BONE_MOLDING",				sort = 100, icon = "ms_crafticon.tex",	crafting_station = true }
PROTOTYPER_DEFS.screamerhat = {icon_atlas = "images/inventoryimages/ms_crafticons.xml", icon_image = "ms_bone_crafticon.tex",		is_crafting_station = true,		action_str = "FORGE",		filter_text = STRINGS.UI.CRAFTING_STATION_FILTERS.LUNARFORGING}

    

-- 耐久消耗（占最大耐久比例）；33%/66% 按 1/3、2/3 计
local CUBE_RECIPES =
{
	{
		name = "ms_alterguardianhatshard",
		product = "alterguardianhatshard",
		ingredient = "moonglass_charged",
		cost = 0.3,
	},
	{
		name = "ms_shroom_skin",
		product = "shroom_skin",
		ingredient = "shroomcake",
		cost = 0.15,
	},
	{
		name = "ms_dragon_scales",
		product = "dragon_scales",
		ingredient = "charcoal",
		amount = 40,
		cost = 0.15,
	},
	{
		name = "ms_greengem",
		product = "greengem",
		ingredient = "redgem",
		cost = 0.05,
	},
	{
		name = "ms_deerclops_eyeball",
		product = "deerclops_eyeball",
		ingredient = "milkywhites",
		cost = 0.15,
	},
	{
		name = "ms_klaussackkey",
		product = "klaussackkey",
		ingredients = { "deer_antler1", "deer_antler2", "deer_antler3" },
		cost = 0.3,
		description = "klaussackkey",
	},
	{
		name = "ms_lightninggoathorn",
		product = "lightninggoathorn",
		ingredient = "boneshard",
		cost = 0.05,
	},
	{
		name = "ms_messagebottle",
		product = "messagebottle",
		ingredients = { "messagebottleempty", "papyrus" },
		cost = 0.05,
	},
	{
		name = "ms_dreadstone",
		product = "dreadstone",
		ingredient = "shadowheart",
		cost = 0.3,
		numtogive = 40,
	},
	{
		name = "ms_hivehat",
		product = "hivehat",
		ingredient = "bee",
		cost = 0.3,
	},
	{
		name = "ms_royal_jelly",
		product = "royal_jelly",
		ingredient = "honey",
		cost = 0.15,
	},
	{
		name = "ms_skeletonhat",
		product = "skeletonhat",
		ingredient = "cotl_trinket",
		cost = 0.6,
	},
	{
		name = "ms_mandrake",
		product = "mandrake",
		ingredient = "carrot",
		cost = 0.15,
	},
}

local RECIPE_COST = {}
for _, def in ipairs(CUBE_RECIPES) do
	RECIPE_COST[def.name] = def.cost
end

------------------------------------------------------------------------------------------------------------------------

-- custom_pos：不进下方 11x2 分类网格（否则会排到「全部」后面另起一行）。
-- 按钮放到顶栏，和收藏 / 节日专属同一行。
AddRecipeFilter({
	name = "MOUNTAIN_SCIENCE",
	atlas = "images/inventoryimages/ms_crafticons.xml",
	image = "ms_crafticon.tex",
	custom_pos = true,
})



local CUBE_ATLAS = "images/inventoryimages/mountain_items.xml"

local function GetItemPercentUsed(item)
	if item == nil then
		return 0
	end
	if item.components.finiteuses ~= nil then
		return item.components.finiteuses:GetPercent()
	end
	local invitem = item.replica ~= nil and item.replica.inventoryitem or nil
	if invitem ~= nil and invitem.classified ~= nil then
		local v = invitem.classified.percentused:value()
		if v ~= nil and v ~= 255 then
			return v / 100
		end
	end
	return 0
end

local function TryAddCube(cubes, seen, item)
	if item == nil or seen[item] or item.prefab ~= CUBE_PREFAB then
		return
	end
	local pct = GetItemPercentUsed(item)
	if pct > 0 then
		seen[item] = true
		table.insert(cubes, item)
	end
end

local function AddCubesFromItemTable(cubes, seen, items)
	if items == nil then
		return
	end
	for _, item in pairs(items) do
		TryAddCube(cubes, seen, item)
	end
end

-- 收集身上所有可用转化方块（主机 components / 客户端 replica）
local function CollectTransformationCubes(inst)
	local cubes = {}
	local seen = {}

	if inst.components.inventory ~= nil then
		for _, item in ipairs(inst.components.inventory:FindItems(function(item)
			return item.prefab == CUBE_PREFAB and GetItemPercentUsed(item) > 0
		end)) do
			TryAddCube(cubes, seen, item)
		end
		for container_inst in pairs(inst.components.inventory.opencontainers) do
			local container = container_inst.components.container or container_inst.components.inventory
			if container ~= nil and container.FindItems ~= nil then
				for _, item in ipairs(container:FindItems(function(item)
					return item.prefab == CUBE_PREFAB and GetItemPercentUsed(item) > 0
				end)) do
					TryAddCube(cubes, seen, item)
				end
			end
		end
	else
		local inv = inst.replica.inventory
		if inv ~= nil then
			AddCubesFromItemTable(cubes, seen, inv:GetItems())
			TryAddCube(cubes, seen, inv:GetActiveItem())
			local overflow = inv:GetOverflowContainer()
			if overflow ~= nil and overflow.GetItems ~= nil then
				AddCubesFromItemTable(cubes, seen, overflow:GetItems())
			end
			local open = inv:GetOpenContainers()
			if open ~= nil then
				for container_inst in pairs(open) do
					local container = container_inst.replica ~= nil and container_inst.replica.container or nil
					if container ~= nil and container.GetItems ~= nil then
						AddCubesFromItemTable(cubes, seen, container:GetItems())
					end
				end
			end
		end
	end

	table.sort(cubes, function(a, b)
		return GetItemPercentUsed(a) < GetItemPercentUsed(b)
	end)

	return cubes
end

-- cost 以「一个满耐久方块」为 1；多个方块的剩余百分比可累加
local function GetTotalCubePercent(inst)
	local total = 0
	for _, cube in ipairs(CollectTransformationCubes(inst)) do
		total = total + GetItemPercentUsed(cube)
	end
	return total
end

local function HasCubeDurability(inst, cost)
	return GetTotalCubePercent(inst) + 1e-4 >= cost
end

local function ConsumeCubeDurability(inst, cost)
	local remaining = cost
	local cubes = CollectTransformationCubes(inst)
	if #cubes == 0 then
		return false
	end

	for _, cube in ipairs(cubes) do
		if remaining <= 1e-6 then
			break
		end
		if not cube:IsValid() or cube.components.finiteuses == nil then
			-- skip
		else
			local finiteuses = cube.components.finiteuses
			local pct = finiteuses:GetPercent()
			if pct <= 0 then
				-- skip
			elseif pct + 1e-6 >= remaining then
				finiteuses:Use(finiteuses.total * remaining)
				remaining = 0
				break
			else
				remaining = remaining - pct
				finiteuses:Use(finiteuses.current)
			end
		end
	end

	return remaining <= 1e-4
end

local function CanBuildWithCube(recipe, builder)
	local cost = RECIPE_COST[recipe.name]
	if cost == nil then
		return true
	end
	if not builder:HasTag(BUILDER_TAG) or not HasCubeDurability(builder, cost) then
		return false, "MOUNTAIN_CUBE"
	end
	return true
end

for _, def in ipairs(CUBE_RECIPES) do
	local config = {
		product = def.product,
		description = def.description or def.product,
		image = def.product..".tex",
		builder_tag = BUILDER_TAG,
		no_deconstruction = true,
		numtogive = def.numtogive,
		canbuild = CanBuildWithCube,
		mountain_cube_cost = def.cost,
	}

	local ingredients = {}
	if def.ingredients ~= nil then
		for _, prefab in ipairs(def.ingredients) do
			table.insert(ingredients, Ingredient(prefab, 1))
		end
	else
		table.insert(ingredients, Ingredient(def.ingredient, def.amount or 1))
	end
	-- amount 0：仅展示 / 要求持有，不整颗消耗；耐久由制作回调按百分比扣除
	table.insert(ingredients, Ingredient(CUBE_PREFAB, 0, CUBE_ATLAS))

	AddRecipe2(
		def.name,
		ingredients,
		TECH.NONE,
		config,
		{ "MOUNTAIN_SCIENCE" }
	)
	RemoveRecipeFromFilter(def.name, "MODS")
end

------------------------------------------------------------------------------------------------------------------------
-- 物品栏持有方块 → 解锁过滤器 / 配方

local function RefreshMountainScienceTag(inst)
	if inst.components.inventory == nil then
		return
	end
	local has = inst.components.inventory:Has(CUBE_PREFAB, 1, true)
	if has then
		inst:AddTag(BUILDER_TAG)
	else
		inst:RemoveTag(BUILDER_TAG)
	end
	inst:PushEvent("refreshcrafting")
end

local function OnBuildMountainScience(inst, data)
	if data == nil or data.recipe == nil then
		return
	end
	if inst.components.builder ~= nil and inst.components.builder.freebuildmode then
		return
	end
	local cost = RECIPE_COST[data.recipe.name] or data.recipe.mountain_cube_cost
	if cost == nil then
		return
	end
	ConsumeCubeDurability(inst, cost)
end

AddPlayerPostInit(function(inst)
	if not TheWorld.ismastersim then
		return
	end

	inst:DoTaskInTime(0, RefreshMountainScienceTag)

	inst:ListenForEvent("itemget", function()
		RefreshMountainScienceTag(inst)
	end)
	inst:ListenForEvent("itemlose", function()
		RefreshMountainScienceTag(inst)
	end)
	inst:ListenForEvent("builditem", OnBuildMountainScience)
	inst:ListenForEvent("buildstructure", OnBuildMountainScience)
end)

------------------------------------------------------------------------------------------------------------------------
-- HasIngredients：耐久不足时视为材料不够（制作按钮置灰；主机 + 客户端）

local function PatchHasIngredients(self)
	local old_HasIngredients = self.HasIngredients
	function self:HasIngredients(recipe)
		if not old_HasIngredients(self, recipe) then
			return false
		end
		if type(recipe) == "string" then
			recipe = GetValidRecipe(recipe)
		end
		if recipe == nil then
			return false
		end
		local cost = RECIPE_COST[recipe.name] or recipe.mountain_cube_cost
		if cost == nil then
			return true
		end
		return HasCubeDurability(self.inst, cost)
	end
end

AddComponentPostInit("builder", PatchHasIngredients)
AddClassPostConstruct("components/builder_replica", PatchHasIngredients)

------------------------------------------------------------------------------------------------------------------------
-- 制作栏材料栏：显示方块当前合计耐久 / 所需耐久，不足时标红
--
-- 关键因：PopulateRecipeDetailPanel 里是
--   root_right:AddChild(CraftingMenuIngredients(owner, 4, recipe))
-- 构造函数会立刻 SetRecipe，此时 ingredients 还没有 parent。
-- 在未入树时创建的 Text 常常不渲染；拿起/放下物品会走「已入树」的
-- SetRecipe 刷新，所以百分比才出现。切换配方会重新构造，问题再现。
-- 修复：入树后再刷一次；未入树则 DoTaskInTime(0) 延迟刷。

local Text = require("widgets/text")

local function UpdateCubeIngredientDisplay(ingredients_widget, recipe)
	if ingredients_widget == nil or recipe == nil then
		return
	end
	local cost = RECIPE_COST[recipe.name]
	if cost == nil or ingredients_widget.ingredient_widgets == nil then
		return
	end

	local have = GetTotalCubePercent(ingredients_widget.owner)
	local has_enough = have + 1e-4 >= cost
	local have_pct = math.floor(have * 100 + 0.5)
	local cost_pct = math.floor(cost * 100 + 0.5)

	local num = ingredients_widget.num_items or 1
	local scale = math.min(1, (ingredients_widget.max_ingredients_wide or 4) / math.max(1, num))
	local quant_text_scale = math.max(1, 1 / (scale * 1.125))
	if ingredients_widget.extra_quantity_scale ~= nil then
		quant_text_scale = quant_text_scale * ingredients_widget.extra_quantity_scale
	end

	for _, ing in ipairs(ingredients_widget.ingredient_widgets) do
		if ing.recipe_type == CUBE_PREFAB and ing.inst:IsValid() then
			ing.has_enough = has_enough
			ing:Enable()
			ing:SetClickable(false)

			local atlas = resolvefilepath("images/hud.xml")
			local tex = has_enough and "inv_slot.tex" or "resource_needed.tex"
			ing:SetTextures(atlas, tex, tex, tex, tex, tex)

			if ing.quant ~= nil then
				ing.quant:Kill()
				ing.quant = nil
			end
			ing.quant = ing:AddChild(Text(SMALLNUMBERFONT, JapaneseOnPS4() and 30 or 24))
			ing.quant:SetPosition(7, -32, 0)
			ing.quant:SetScale(quant_text_scale, quant_text_scale)
			ing.quant:SetString(string.format("%d%%/%d%%", have_pct, cost_pct))
			ing.quant:Show()
			ing.quant:MoveToFront()
			if has_enough then
				ing.quant:SetColour(1, 1, 1, 1)
			else
				ing.quant:SetColour(255 / 255, 155 / 255, 155 / 255, 1)
			end

			local tip = STRINGS.NAMES.MOUNTAIN_TRANSFORMATION_CUBE or CUBE_PREFAB
			if not has_enough then
				tip = tip.."\n"..(STRINGS.UI.CRAFTING.MOUNTAIN_CUBE or "")
			end
			ing:SetTooltip(tip)
		end
	end
end

AddClassPostConstruct("widgets/redux/craftingmenu_ingredients", function(self)
	local old_SetRecipe = self.SetRecipe
	function self:SetRecipe(recipe, ...)
		old_SetRecipe(self, recipe, ...)
		if recipe == nil or RECIPE_COST[recipe.name] == nil then
			return
		end

		local function apply()
			if self.inst:IsValid() and self.recipe == recipe then
				UpdateCubeIngredientDisplay(self, recipe)
			end
		end

		-- 已挂到 UI 树：立刻刷；构造阶段尚未 AddChild：延迟到下一帧
		if self.parent ~= nil then
			apply()
		else
			self.inst:DoTaskInTime(0, apply)
		end
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- 详情面板填完后（ingredients 已 AddChild）再强制刷一次百分比

AddClassPostConstruct("widgets/redux/craftingmenu_details", function(self)
	local old_Populate = self.PopulateRecipeDetailPanel
	function self:PopulateRecipeDetailPanel(data, skin_name, ...)
		local ret = old_Populate(self, data, skin_name, ...)
		if self.ingredients ~= nil
			and data ~= nil
			and data.recipe ~= nil
			and RECIPE_COST[data.recipe.name] ~= nil then
			UpdateCubeIngredientDisplay(self.ingredients, data.recipe)
		end
		return ret
	end

	local old_UpdateBuildButton = self.UpdateBuildButton
	function self:UpdateBuildButton(...)
		old_UpdateBuildButton(self, ...)
		if self.data == nil or self.data.recipe == nil then
			return
		end
		local cost = RECIPE_COST[self.data.recipe.name]
		if cost == nil then
			return
		end
		if HasCubeDurability(self.owner, cost) then
			return
		end

		local meta = self.data.meta
		if meta == nil or meta.build_state == "hint" or meta.build_state == "hide" then
			return
		end

		local teaser = self.build_button_root.teaser
		local button = self.build_button_root.button
		local msg = STRINGS.UI.CRAFTING.MOUNTAIN_CUBE

		if TheInput:ControllerAttached() then
			teaser:SetSize(20)
			teaser:UpdateOriginalSize()
			teaser:SetMultilineTruncatedString(msg, 2, (self.panel_width / 2) * 0.8, nil, false, true)
			teaser:Show()
			button:Hide()
		else
			button:Hide()
			teaser:SetSize(20)
			teaser:UpdateOriginalSize()
			teaser:SetMultilineTruncatedString(msg, 2, (self.panel_width / 2) * 0.8, nil, false, true)
			teaser:Show()
		end
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- 制作栏顶栏：转化过滤器放在收藏右侧（节日专属同排），无方块时隐藏。
-- 参考 tmp_ref/.../craftingmenu_widget.lua 的 SPECIAL_EVENT / UpdateEventButtonLayout。

local CUBE_FILTER_BUTTON_SIZE = 38
local CUBE_SEARCH_BOX_HEIGHT = 40

AddClassPostConstruct("widgets/redux/craftingmenu_widget", function(self)
	local function EnsureMountainScienceFilterButton(menu)
		if menu.filter_buttons ~= nil and menu.filter_buttons.MOUNTAIN_SCIENCE ~= nil then
			return menu.filter_buttons.MOUNTAIN_SCIENCE
		end
		local filter_def = CRAFTING_FILTERS.MOUNTAIN_SCIENCE
		if filter_def == nil or menu.MakeFilterButton == nil or menu.filter_panel == nil then
			return nil
		end

		local btn = menu.filter_panel:AddChild(menu:MakeFilterButton(filter_def, CUBE_FILTER_BUTTON_SIZE))
		menu.filter_buttons[filter_def.name] = btn
		menu.mountain_science_filter = btn
		if menu.top_row_widgets ~= nil then
			table.insert(menu.top_row_widgets, 2, btn)
		end
		btn:Hide()
		return btn
	end

	local function LayoutMountainScienceTopRow(menu)
		local btn = EnsureMountainScienceFilterButton(menu)
		if btn == nil or menu.grid_left == nil or menu.grid_button_space == nil then
			return
		end

		local show_cube = menu.owner ~= nil and menu.owner:HasTag(BUILDER_TAG)
		if show_cube then
			btn:Show()
		else
			btn:Hide()
			if menu.current_filter_name == "MOUNTAIN_SCIENCE" then
				menu:SelectFilter(CRAFTING_FILTERS.FAVORITES.name, true)
			end
		end

		local y = -2
		if menu.favorites_filter ~= nil then
			y = menu.favorites_filter:GetPosition().y
		end

		-- 顶栏从左起：收藏 | 转化(可选) | 节日(可选) | 制作站
		local slot = 1
		if show_cube then
			btn:SetPosition(menu.grid_left + menu.grid_button_space * slot, y)
			slot = slot + 1
		end

		if menu.special_event_filter ~= nil then
			menu.special_event_filter:SetPosition(menu.grid_left + menu.grid_button_space * slot, y)
			if menu.event_layout then
				slot = slot + 1
			end
		end

		if menu.crafting_station_filter ~= nil then
			menu.crafting_station_filter:SetPosition(menu.grid_left + menu.grid_button_space * slot, y)
		end

		local extra = (show_cube and 1 or 0) + (menu.event_layout and 1 or 0)
		local search_spaces = 6.5 - extra * 1.5
		if menu.search_box ~= nil
			and menu.search_box.textbox_root ~= nil
			and menu.search_box.textbox_root.textbox_bg ~= nil
			and menu.search_box.textbox_root.textbox ~= nil then
			menu.search_box.textbox_root.textbox_bg:ScaleToSize(menu.grid_button_space * search_spaces, CUBE_SEARCH_BOX_HEIGHT)
			menu.search_box.textbox_root.textbox:SetRegionSize(menu.grid_button_space * search_spaces - 30, CUBE_SEARCH_BOX_HEIGHT)
		end
	end

	EnsureMountainScienceFilterButton(self)
	LayoutMountainScienceTopRow(self)

	local old_UpdateFilterButtons = self.UpdateFilterButtons
	function self:UpdateFilterButtons(...)
		local result = old_UpdateFilterButtons(self, ...)
		LayoutMountainScienceTopRow(self)
		return result
	end

	local old_UpdateEventButtonLayout = self.UpdateEventButtonLayout
	function self:UpdateEventButtonLayout(...)
		old_UpdateEventButtonLayout(self, ...)
		LayoutMountainScienceTopRow(self)
	end

	local old_OnCraftingMenuOpen = self.OnCraftingMenuOpen
	function self:OnCraftingMenuOpen(...)
		LayoutMountainScienceTopRow(self)
		return old_OnCraftingMenuOpen(self, ...)
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- 保留原有：山地雪球 → 冰块

AddRecipe2("mountain_snowball_ice",
	{ Ingredient("mountain_snowball", 2, "images/inventoryimages/mountain_items.xml") },
	TECH.SCIENCE_ONE,
	{
		product = "ice",
		description = "mountain_snowball_ice",
		image = "ice.tex",
	},
	{ "REFINE", "COOKING" }
)

-- Tool recipies
AddRecipe2("mountain_copper_pickaxe", { Ingredient("twigs", 2), Ingredient("ms_copper_detail", 1) }, TECH.SCIENCE_TWO, { image = "mountain_copper_pickaxe_1.tex" }, {"TOOLS"})
AddRecipe2("mountain_aluminum_pickaxe", { Ingredient("twigs", 2), Ingredient("ms_alu_detail", 1) }, TECH.SCIENCE_TWO, nil, {"TOOLS"})
AddRecipe2("mountain_super_gildedpickaxe", { Ingredient("goldenpickaxe", 1), Ingredient("ms_gold_detail", 1) }, TECH.SCIENCE_TWO, nil, {"TOOLS"})
AddRecipe2("mountain_copper_axe", { Ingredient("twigs", 2), Ingredient("ms_copper_detail", 1) }, TECH.SCIENCE_TWO, { image = "mountain_copper_axe_1.tex" }, {"TOOLS"})
AddRecipe2("mountain_aluminum_axe", { Ingredient("twigs", 2), Ingredient("ms_alu_detail", 1) }, TECH.SCIENCE_TWO, nil, {"TOOLS"})
AddRecipe2("mountain_super_gildedaxe", { Ingredient("goldenaxe", 1), Ingredient("ms_gold_detail", 1) }, TECH.SCIENCE_TWO, nil, {"TOOLS"})
AddRecipe2("mountain_super_gildedshovel", { Ingredient("goldenshovel", 1), Ingredient("ms_gold_detail", 1) }, TECH.SCIENCE_TWO, nil, {"TOOLS"})
AddRecipe2("screamer_sewingkit", { Ingredient("boneshard", 4),  Ingredient("screamer_hair", 2)}, TECH.NONE, {nounlock=true, builder_tag="bonemolder"})

-- Weapons
AddRecipe2("mountain_copper_bat",  { Ingredient("ms_copper_detail", 2) }, TECH.SCIENCE_TWO, { image = "mountain_copper_bat_1.tex"}, {"WEAPONS"})
AddRecipe2("mountain_aluminum_dagger", { Ingredient("twigs", 2), Ingredient("ms_alu_detail", 1) }, TECH.SCIENCE_TWO, nil, {"WEAPONS"})
AddRecipe2("mountain_yoth_lance", { Ingredient("twigs", 4), Ingredient("ms_bronze_detail", 2) }, TECH.SCIENCE_TWO, nil, {"WEAPONS"})
AddRecipe2("mountain_wathgrithr_shield", { Ingredient("ms_bronze_detail", 2), Ingredient("pigskin", 1)}, TECH.SCIENCE_TWO, nil, {"WEAPONS", "ARMOUR"})
AddRecipe2("mountain_windhorn", { Ingredient("ms_bronze_detail", 1), Ingredient("mountain_goapaca_horn", 1), Ingredient("goose_feather", 3)}, TECH.SCIENCE_TWO,  nil, {"WEAPONS", "MAGIC"})
AddRecipe2("ms_blowdart_green", { Ingredient("ms_whiteberry", 1, "images/inventoryimages/mountain_items.xml"), Ingredient("cutreeds", 2), Ingredient("ms_feather_green", 1, "images/inventoryimages/mountain_items.xml") }, TECH.SCIENCE_TWO, { atlas = "images/inventoryimages/mountain_items.xml", image = "ms_blowdart_green.tex" }, { "WEAPONS" })
AddRecipe2("ms_blowdart_grey", { Ingredient("flint", 1), Ingredient("cutreeds", 2), Ingredient("ms_feather_grey", 1, "images/inventoryimages/mountain_items.xml") }, TECH.SCIENCE_TWO, { atlas = "images/inventoryimages/mountain_items.xml", image = "ms_blowdart_grey.tex" }, { "WEAPONS" })
AddRecipe2("ms_blowdart_brown", { Ingredient("ms_bracket_fungus", 1, "images/inventoryimages/mountain_items.xml"), Ingredient("cutreeds", 2), Ingredient("ms_feather_brown", 1, "images/inventoryimages/mountain_items.xml") }, TECH.SCIENCE_TWO, { atlas = "images/inventoryimages/mountain_items.xml", image = "ms_blowdart_brown.tex" }, { "WEAPONS" })

-- Armour
AddRecipe2("mountain_helmet_copper", { Ingredient("ms_bronze_detail", 2) }, TECH.SCIENCE_TWO, nil, {"ARMOUR"})
AddRecipe2("mountain_armor_copper", { Ingredient("ms_bronze_detail", 2) }, TECH.SCIENCE_TWO, nil, {"ARMOUR"})
AddRecipe2("hat_tinfoil", { Ingredient("ms_alu_ore", 4) }, TECH.MAGIC_THREE, nil, {"MAGIC", "CLOTHING"})

-- Smithing
AddRecipe2("ms_furnace", { Ingredient("cutstone", 10), Ingredient("ms_coal", 3) }, TECH.SCIENCE_TWO, {placer = "ms_furnace_placer"}, {"STRUCTURES"})
AddRecipe2("ms_anvil", { Ingredient("cutstone", 5), Ingredient("ms_alu_ore", 3) }, TECH.SCIENCE_TWO, {placer = "ms_anvil_placer"}, {"STRUCTURES"})

AddRecipe2("ms_golden_apple",
	{
		Ingredient("ms_apple", 1, "images/inventoryimages/mountain_items.xml"),
		Ingredient("ms_gold_ingot", 8, "images/inventoryimages/inventoryimages_ingots.xml"),
	},
	TECH.SCIENCE_TWO,
	nil,
	{ "RESTORATION" }
)

--Turfs
AddRecipe2("turf_ms_brick", { Ingredient("cutstone", 1)}, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})
AddRecipe2("turf_ms_cave",  { Ingredient("rocks", 2)}, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})
AddRecipe2("turf_ms_snow",  { Ingredient("mountain_snowball", 2)}, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})
AddRecipe2("turf_ms_mountain_high", { Ingredient("flint", 2)}, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})
AddRecipe2("turf_ms_mountain_low", { Ingredient("cutgrass", 1), Ingredient("rocks", 1) }, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})
AddRecipe2("turf_ms_mountain_low_2", { Ingredient("cutgrass", 2)}, TECH.TURFCRAFTING_TWO, {numtogive=4}, {"DECOR"})

-- Structures
AddRecipe2("ms_bone_table", { Ingredient("log", 2), Ingredient("rope", 1), Ingredient("boneshard", 4)}, TECH.NONE, {nounlock=true, builder_tag="bonemolder", placer="ms_bone_table_placer", min_spacing=1.8})
AddRecipe2("ms_bone_chair", { Ingredient("log", 1), Ingredient("boneshard", 2)}, TECH.NONE, {nounlock=true, builder_tag="bonemolder", placer="ms_bone_chair_placer", min_spacing=1.8})
AddRecipe2("ms_bone_flowervase", { Ingredient("boneshard", 2)}, TECH.NONE, {nounlock=true, builder_tag="bonemolder"})
AddRecipe2("ms_bone_torch", { Ingredient("twigs", 4), Ingredient("charcoal", 1), Ingredient("boneshard", 2)}, TECH.NONE, {nounlock=true, builder_tag="bonemolder", placer="ms_bone_torch_placer", min_spacing=1.8})
AddRecipe2("ms_refractory_gem_kit", { Ingredient("ms_crystal", 8), Ingredient("ms_copper_detail", 2)}, TECH.SCIENCE_TWO, {numtogive=4}, {"STRUCTURES", "DECOR"})

-- Misc Items
AddRecipe2("screamer_totem", { Ingredient("ms_weird_bone_1", 1),  Ingredient("ms_weird_bone_2", 1),  Ingredient("ms_weird_bone_3", 1),  Ingredient("screamer_hair", 1)}, TECH.MAGIC_THREE, nil, {"MAGIC"})