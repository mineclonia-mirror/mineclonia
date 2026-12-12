local fuel_cache = {}

-- Returns the burntime of an item
-- Returns false otherwise
function mcl_util.get_burntime(item)
	assert(core.get_current_modname() == nil, "mcl_util.is_fuel and mcl_util.get_burntime cannot be called when loading mods")
	if fuel_cache[item] == nil then
		fuel_cache[item] = core.get_craft_result({method = "fuel", width = 1, items = {item}}).time
	end

	return fuel_cache[item]
end

-- Returns true if item (itemstring or ItemStack) can be used as a furnace fuel.
-- Returns false otherwise
function mcl_util.is_fuel(item)
	return mcl_util.get_burntime(item) ~= 0
end

function mcl_util.calculate_durability(itemstack)
	local uses
	local name = itemstack:get_name()
	local armor_uses = core.get_item_group(name, "mcl_armor_uses")

	if armor_uses > 0 then
		uses = armor_uses
	else
		local def = itemstack:get_definition()
		if def then
			local fixed_uses = def._mcl_uses
			if fixed_uses then
				uses = fixed_uses
			end
		end

		local _, groupcap = next(itemstack:get_tool_capabilities().groupcaps)
		uses = uses or (groupcap or {}).uses
	end

	return uses or 0
end

function mcl_util.use_item_durability(itemstack, uses_points, wear_points)
	local chance = 1.0
	local item_name = itemstack:get_name()
	local elytra = core.get_item_group(item_name, "elytra")
	local armor_uses = core.get_item_group(item_name, "mcl_armor_uses")
	local unbreaking = mcl_enchanting.get_enchantment(itemstack, "unbreaking")

	if unbreaking > 0 then
		if armor_uses > 0 and elytra == 0 then
			chance = 0.6 + 0.4 / (unbreaking + 1)
		else
			chance = 1.0 / (unbreaking + 1)
		end
	end

	if math.random() < chance then
		if uses_points and uses_points > 0 then
			local uses = mcl_util.calculate_durability(itemstack)

			itemstack:add_wear_by_uses(math.floor(uses / uses_points))
		elseif wear_points and wear_points > 0 then
			itemstack:add_wear(wear_points)
		end
	end
end

function mcl_util.is_item_or_in_group(itemname, group_or_item)
	if group_or_item:sub(1,6) == "group:" then
		local g = core.get_item_group(itemname, group_or_item:sub(7))
		return g ~= 0 and g or false
	end
	return itemname == group_or_item
end

function mcl_util.create_tool_group_drops(group, drop, rarity)
	if type(group) == "string" then
		group = { group }
	end
	if type(drop) == "string" then
		drop = { drop }
	end
	return {
		max_items = 1,
		items = {
			{
				rarity = rarity,
				tool_groups = group,
				items = drop,
			}
		},
	}
end
