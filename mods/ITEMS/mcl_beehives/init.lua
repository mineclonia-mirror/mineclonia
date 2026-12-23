mcl_beehives = {}
local S = core.get_translator(core.get_current_modname())

local MAX_BEES = 3
local MIN_RESIDENCE_TIME = 120

local function bee_key(i)
	return "mcl_beehives:bee_" .. i
end

local function release_bee(home, front, digger)
	local o = core.add_entity(front, "mobs_mc:bee", core.serialize({ _home = home }))
	if not o then
		core.log("warning", ("Failed to spawn mobs_mc:bee at %s"):format(core.pos_to_string(front)))
		return false
	end
	if digger then
		local l = o:get_luaentity()
		if l then
			l:receive_attack(digger)
		end
	end
	return true
end

local function release_destroyed_hive(pos, oldmeta, digger)
	for i = 1, MAX_BEES do
		local key = bee_key(i)
		if oldmeta.fields[key] then
			release_bee(nil, pos, digger)
		end
	end
end

local function count_bees(oldmeta)
	local count = 0
	for i = 1, MAX_BEES do
		if oldmeta.fields[bee_key(i)] then
			count = count + 1
		end
	end
	return count
end

-- Function to allow harvesting honey and honeycomb from the beehive and bee nest.
local function honey_harvest(pos, node, player, itemstack)
	local inv = player:get_inventory()
	local shears = core.get_item_group(player:get_wielded_item():get_name(), "shears") > 0
	local bottle = player:get_wielded_item():get_name() == "mcl_potions:glass_bottle"
	local original_block = "mcl_beehives:bee_nest"
	local is_creative = core.is_creative_enabled(player:get_player_name())
	if node.name == "mcl_beehives:beehive_5" then
		original_block = "mcl_beehives:beehive"
	end

	local campfire_area = vector.offset(pos, 0, -5, 0)
	local campfire = core.find_nodes_in_area(pos, campfire_area, "group:lit_campfire")

	if bottle or shears then
		local name = player:get_player_name()
		if core.is_protected(pos, name) then
			core.record_protection_violation(pos, name)
			return itemstack
		end
		if bottle then
			local honey = "mcl_honey:honey_bottle"
			if inv:room_for_item("main", honey) then
				inv:add_item("main", "mcl_honey:honey_bottle")
				if not is_creative then
					itemstack:take_item()
				end
				if campfire[1] then
					awards.unlock(player:get_player_name(), "mcl:bee_our_guest")
				end
			end
		else
			core.add_item(pos, "mcl_honey:honeycomb 3")
			if not core.is_creative_enabled(player:get_player_name()) then
				local idef = itemstack:get_definition()
				itemstack:add_wear_by_uses(mcl_util.calculate_durability(itemstack))
				if itemstack:get_count() == 0 and idef.sound and idef.sound.breaks then
					core.sound_play(idef.sound.breaks, {pos=player:get_pos(), gain=0.5}, true)
				end
			end
		end
		if not campfire[1] then
			mcl_beehives.release_bees(pos, true, player)
		end
		node.name = original_block
		mcl_redstone.swap_node(pos, node)
	end
	return mcl_util.return_itemstack_if_alive(player, itemstack)
	-- returning the old itemstack here would result in it still being in hand *after* death
end

local function make_silktouch_stack(node_name, oldmeta)
	local stack = ItemStack(node_name)
	local meta = stack:get_meta()
	for i = 1, MAX_BEES do
		local key = bee_key(i)
		if oldmeta.fields[key] then
			meta:set_string(key, oldmeta.fields[key])
		end
	end
	return stack
end

local function dig_hive(pos, node, oldmeta, digger)
	local beehive = core.get_item_group(node.name, "beehive") ~= 0
	local beenest = core.get_item_group(node.name, "bee_nest") ~= 0
	if not core.is_player(digger) then
		if beehive then
			core.add_item(pos, "mcl_beehives:beehive")
		end
		return
	end
	local wield_item = digger:get_wielded_item()
	local silk_touch = mcl_enchanting.has_enchantment(wield_item, "silk_touch")
	local is_creative = core.is_creative_enabled(digger:get_player_name())
	local inv = digger:get_inventory()

	if beehive then
		if not is_creative then
			if not silk_touch then
				release_destroyed_hive(pos, oldmeta, digger)
				core.add_item(pos, "mcl_beehives:beehive")
			else
				core.add_item(pos, make_silktouch_stack(node.name, oldmeta))
			end
		elseif is_creative and inv:room_for_item("main", "mcl_beehives:beehive") and not inv:contains_item("main", "mcl_beehives:beehive") then
			inv:add_item("main", "mcl_beehives:beehive")
		end
	elseif beenest then
		if not is_creative then
			if silk_touch and wield_item:get_name() ~= "mcl_enchanting:book_enchanted" then
				if count_bees(oldmeta) == MAX_BEES then
					awards.unlock(digger:get_player_name(), "mcl:total_beelocation")
				end
				core.add_item(pos, make_silktouch_stack(node.name, oldmeta))
			else
				release_destroyed_hive(pos, oldmeta, digger)
			end
		elseif is_creative and inv:room_for_item("main", "mcl_beehives:bee_nest") and not inv:contains_item("main", "mcl_beehives:bee_nest") then
			inv:add_item("main", "mcl_beehives:bee_nest")
		end
	end
end

local tpl_beehive = {
	description = S("Beehive"),
	_doc_items_longdesc = S("Artificial bee nest."),
	tiles = {
		"mcl_beehives_beehive_end.png", "mcl_beehives_beehive_end.png",
		"mcl_beehives_beehive_side.png", "mcl_beehives_beehive_side.png",
		"mcl_beehives_beehive_side.png", "mcl_beehives_beehive_front.png",
	},
	paramtype2 = "facedir",
	groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 5, material_wood = 1, beehive = 1, unmovable_by_piston = 1, comparator_signal = 0},
	sounds = mcl_sounds.node_sound_wood_defaults(),
	_mcl_hardness = 0.6,
	_mcl_burntime = 15,
	_mcl_baseitem = "mcl_beehives:beehive",
	drop = "",
	after_dig_node = dig_hive,
	after_place_node = function(pos, _, itemstack)
		local m = core.get_meta(pos)
		local item_meta = itemstack:get_meta()
		for i = 1, MAX_BEES do
			local key = bee_key(i)
			if item_meta:contains(key) then
				m:set_string(key, item_meta:get_string(key))
			end
		end
		m:set_string("mcl_beehives:initialized", "true")
	end,
}

local tpl_bee_nest = table.merge(tpl_beehive, {
	description = S("Bee Nest"),
	_doc_items_longdesc = S("A naturally generating block that houses bees and a tasty treat...if you can get it."),
	tiles = {
		"mcl_beehives_bee_nest_top.png", "mcl_beehives_bee_nest_bottom.png",
		"mcl_beehives_bee_nest_side.png", "mcl_beehives_bee_nest_side.png",
		"mcl_beehives_bee_nest_side.png", "mcl_beehives_bee_nest_front.png",
	},
	groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 30, bee_nest = 1, comparator_signal = 0 },
	_mcl_hardness = 0.3,
	_mcl_baseitem = "mcl_beehives:bee_nest",
})

core.register_node("mcl_beehives:beehive", tpl_beehive)

for l = 1, 4 do
	local name = "mcl_beehives:beehive_" .. l
	core.register_node(name, table.merge(tpl_beehive, {
		groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 5, material_wood = 1, not_in_creative_inventory = 1, beehive = 1, honey_level = l, unmovable_by_piston = 1,  comparator_signal = l},
	}))
end

core.register_node("mcl_beehives:beehive_5", table.merge(tpl_beehive, {
	groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 5, material_wood = 1, not_in_creative_inventory = 1, beehive = 1, honey_level = 5, unmovable_by_piston = 1,  comparator_signal = 5},
	on_rightclick = honey_harvest,
	tiles = {
		"mcl_beehives_beehive_end.png", "mcl_beehives_beehive_end.png",
		"mcl_beehives_beehive_side.png", "mcl_beehives_beehive_side.png",
		"mcl_beehives_beehive_side.png", "mcl_beehives_beehive_front_honey.png",
	},
}))


core.register_node("mcl_beehives:bee_nest", tpl_bee_nest)

for i = 1, 4 do
	local name = "mcl_beehives:bee_nest_"..i
	core.register_node(name, table.merge(tpl_bee_nest, {
		groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 30, not_in_creative_inventory = 1, bee_nest = 1, honey_level = i, comparator_signal = i },
	}))
end

core.register_node("mcl_beehives:bee_nest_5", table.merge(tpl_bee_nest, {
	tiles = {
		"mcl_beehives_bee_nest_top.png", "mcl_beehives_bee_nest_bottom.png",
		"mcl_beehives_bee_nest_side.png", "mcl_beehives_bee_nest_side.png",
		"mcl_beehives_bee_nest_side.png", "mcl_beehives_bee_nest_front_honey.png",
	},
	groups = { axey = 1, deco_block = 1, flammable = 0, fire_flammability = 30, not_in_creative_inventory = 1, bee_nest = 1, honey_level = 5, comparator_signal = 5 },
	on_rightclick = honey_harvest,
}))

core.register_craft({
	output = "mcl_beehives:beehive",
	recipe = {
		{ "group:wood", "group:wood", "group:wood" },
		{ "mcl_honey:honeycomb", "mcl_honey:honeycomb", "mcl_honey:honeycomb" },
		{ "group:wood", "group:wood", "group:wood" },
	},
})

local function is_bee_hive_or_nest(node)
	if not node or not node.name then
		return false
	end
	return core.get_item_group(node.name, "beehive") ~= 0
		or core.get_item_group(node.name, "bee_nest") ~= 0
end

local function add_level(pos, node, add_levels)
	local def = core.registered_nodes[node.name]
	if def and def._mcl_baseitem then
		local honey_level = core.get_item_group(node.name, "honey_level")
		honey_level = math.min(honey_level + add_levels, 5)
		node.name = def._mcl_baseitem.."_"..honey_level
		mcl_redstone.swap_node(vector.new(pos.x, pos.y, pos.z), node) --make sure mcl_redstone gets a proper vector
	end
end

function mcl_beehives.bees_should_sleep(pos)
	if mcl_worlds.pos_to_dimension(pos) ~= "overworld" then return false end

	if mcl_weather.get_weather() == "rain" then return true end

	local tod = core.get_timeofday() * 24000
	if tod < 6000 or tod > 18000 then return true end
	return false
end

local function initialize(pos)
	local m = core.get_meta(pos)
	if m:get_string("mcl_beehives:initialized") == "" then
		local n = math.random(MAX_BEES - 1, MAX_BEES)
		local time = core.get_gametime()
		for i = 1, MAX_BEES do
			if i <= n then
				m:set_int(bee_key(i), time)
			else
				m:set_string(bee_key(i), "")
			end
		end
		m:set_string("mcl_beehives:initialized", "true")
	end
end

local function find_empty_slot(meta)
	for i = 1, MAX_BEES do
		local key = bee_key(i)
		if not meta:contains(key) then
			return key
		end
	end
end

function mcl_beehives.has_space(pos)
	if not is_bee_hive_or_nest(core.get_node(pos)) then
		return false
	end
	initialize(pos)
	return find_empty_slot(core.get_meta(pos)) ~= nil
end

function mcl_beehives.receive_bee(pos, bee)
	local node = core.get_node(pos)
	if not is_bee_hive_or_nest(node) then
		core.log("error",
			debug.traceback("[mcl_beehives] trying to call receive_bee on non bee hive/nest at " ..
				core.pos_to_string(pos)))
		return false
	end

	initialize(pos)

	-- make sure the bee is adjacent
	if bee.removed then return false end
	local bee_pos = vector.round(bee.object:get_pos())
	if vector.distance(bee_pos, pos) ~= 1 then
		return false
	end

	-- can the bee fit in?
	local m = core.get_meta(pos)
	local key = find_empty_slot(m)
	if not key then
		return false
	end

	-- let the bee in
	m:set_int(key, core.get_gametime())
	if bee._got_nectar then
		local amount = (math.random() < 0.01) and 2 or 1
		add_level(pos, node, amount)
	end
	bee:safe_remove()
	return true
end

function mcl_beehives.release_bees(pos, emergency, digger)
	local meta = core.get_meta(pos)
	local node = core.get_node(pos)
	local front = vector.subtract(pos, core.facedir_to_dir(node.param2))
	local now = core.get_gametime()
	if core.get_node(front).name == "air" then
		for i = 1, MAX_BEES do
			local key = bee_key(i)
			if meta:contains(key) and (emergency or now - meta:get_int(key) >= MIN_RESIDENCE_TIME) then
				if release_bee(pos, front, digger) then
					meta:set_string(key, "")
				end
			end
		end
	end
end

core.register_abm({
	label = "Bees exist nest / Initialize Bee nests",
	nodenames = { "group:beehive", "group:bee_nest" },
	interval = 25,
	chance = 2,
	action = function(pos, _)
		initialize(pos)
		if not mcl_beehives.bees_should_sleep(pos) then
			mcl_beehives.release_bees(pos)
		end
	end,
})
