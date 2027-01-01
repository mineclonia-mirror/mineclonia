local S = core.get_translator(core.get_current_modname())

mcl_compass = {}

local registered_compasses = {}
local player_cache = {}
-- Number of dynamic compass images.
local compass_frames = 32
-- Random compass spinning tick in seconds.
-- Increase if there are performance problems.
local spin_timer_tick = 0.1
local spin_timer = 0
local spin_velocity = 1
-- Initialize random compass frame for spinning compass. It is updated in
-- the compass globalstep function.
local random_frame = math.random(0, compass_frames-1)

core.register_globalstep(function(dtime)
	spin_timer = spin_timer + dtime

	if spin_timer >= spin_timer_tick then
		random_frame = (random_frame + spin_velocity) % compass_frames
		spin_timer = 0
	end
end)

local lodestones = {}

local function add_lodestone(pos)
	lodestones[core.hash_node_position(pos)] = true
end

local function remove_lodestone(pos)
	lodestones[core.hash_node_position(pos)] = nil
end

local function check_lodestone(pos)
	if lodestones[core.hash_node_position(pos)] then
		return true
	end

	local node = core.get_node(pos)

	if node.name == "ignore" then
		core.get_voxel_manip():read_from_map(pos, pos)
		node = core.get_node(pos)
	end

	if node.name == "mcl_compass:lodestone" then
		add_lodestone(pos)
		return true
	else
		return false
	end
end
--- Get compass needle angle.
-- Returns the angle that the compass needle should point at expressed in
-- 360 degrees divided by the number of possible compass image frames.
--
-- pos: position of the compass;
--
-- target: position that the needle points towards;
--
-- dir: rotational direction of the compass;
local function get_compass_angle(pos, target, dir)
	local angle_north = math.deg(math.atan2(target.x - pos.x, target.z - pos.z))

	if angle_north < 0 then angle_north = angle_north + 360 end

	local angle_dir = -math.deg(dir)
	local angle_relative = (angle_north - angle_dir + 180) % 360

	return math.floor((angle_relative/11.25) + 0.5)
end

local function update_compass_img(stack, frame)
	local def = stack:get_definition()
	local img = string.format(def._mcl_compass_img_fmt, frame)
	local m = stack:get_meta()

	m:set_string("inventory_image", img)
	m:set_string("wield_image", img)

	return stack
end

local function update_compass(stack, player)
	local frame = random_frame
	local pos = player:get_pos()
	local name = stack:get_name()
	-- Compasses only work in the overworld.
	if player_cache[player][name].compass_works then
		local spawn_pos = core.setting_get_pos("static_spawnpoint") or vector.new(0, 0, 0)
		local dir = player:get_look_horizontal()

		frame = get_compass_angle(pos, spawn_pos, dir) % compass_frames

		if frame == player_cache[player][name].last_frame then
			return stack
		end
	end

	player_cache[player][name].last_frame = frame

	return update_compass_img(stack, frame)
end
-- Lodestone compasses require special treatment. The final frame of these compasses
-- depends, first and foremost, on the position of the lodestone to which they point.
-- For each lodestone position, it is also necessary to know where in the inventory
-- each compass is located, in order to avoid iterating twice over the slots occupied
-- by the lodestone compasses.
local function update_lodestone_compass(stack, player, index)
	local frame = random_frame
	local lpos_str = stack:get_meta():get_string("pointsto")
	local lpos = core.string_to_pos(lpos_str)
	local name = stack:get_name()

	if not lpos then
		stack:get_meta():set_string("pointsto", "")
	else
		local _, l_dim = mcl_worlds.y_to_layer(lpos.y)
		local pos = player:get_pos()
		local _, p_dim = mcl_worlds.y_to_layer(pos.y)
		-- Compass and lodestone must be in the same dimension.
		if l_dim == p_dim then
			-- Check if lodestone still exists.
			if check_lodestone(lpos) then
				local dir = player:get_look_horizontal()

				frame = get_compass_angle(pos, lpos, dir) % compass_frames
			else
				stack:get_meta():set_string("pointsto", "")
			end
		end
	end

	if player_cache[player][name].last_frame[lpos_str][index] == frame then
		return stack
	end

	player_cache[player][name].last_frame[lpos_str][index] = frame

	return update_compass_img(stack, frame)
end

local function update_recovery_compass(stack, player)
	local frame = random_frame
	local rpos_str =  player:get_meta():get_string("mcl_compass:recovery_pos")
	local rpos = core.string_to_pos(rpos_str)
	local name = stack:get_name()

	if rpos then
		local _, r_dim = mcl_worlds.y_to_layer(rpos.y)
		local pos = player:get_pos()
		local _, p_dim = mcl_worlds.y_to_layer(pos.y)

		if r_dim == p_dim then
			local dir = player:get_look_horizontal()

			frame = get_compass_angle(pos, rpos, dir) % compass_frames

			if player_cache[player][name].last_frame == frame then
				return stack
			end
		end
	end

	player_cache[player][name].last_frame = frame

	return update_compass_img(stack, frame)
end

mcl_player.register_globalstep(function(player, dtime)
	local inv = player:get_inventory()

	for name, cache in pairs(player_cache[player]) do
		for _, index in pairs(cache.inv_indexes) do
			local stack = inv:get_stack("main", index)

			if stack:get_name() == name then
				local defs = stack:get_definition()

				if defs and defs._mcl_compass_update then
					inv:set_stack("main", index, defs._mcl_compass_update(stack, player, index))
				end
			end
		end

		if name == "mcl_compass:compass" then
			player_cache[player][name].compass_works = mcl_worlds.compass_works(player:get_pos())
		end
	end
end)

function mcl_compass.register_compass(name, def)
	local compass_name = "mcl_compass:"..(def.name or name)

	table.insert(registered_compasses, compass_name)

	core.register_craftitem(":mcl_compass:"..(def.name or name), table.merge({}, def.overrides or {}, {
		groups = table.merge({tool = 1, disable_repair = 1}, def.overrides.groups)
	}))
end
--
-- Node and craftitem definitions.
--
mcl_compass.register_compass("compass", {
	overrides = {
		description = S("Compass"),
		_tt_help = S("Points to the world origin"),
		_doc_items_longdesc = S("Compasses are tools which point to the world origin (X=0, Z=0) or the spawn point in the Overworld."),
		_doc_items_usagehelp = S("A Compass always points to the world spawn point when the player is in the overworld.  In other dimensions, it spins randomly."),
		inventory_image = "mcl_compass_compass_01.png",
		wield_image = "mcl_compass_compass_01.png",
		groups = { compass = 1 },
		_mcl_compass_update = update_compass,
		_mcl_compass_img_fmt = "mcl_compass_compass_%02d.png",
	}
})

core.register_craft({
	output = "mcl_compass:compass",
	recipe = {
		{"", "mcl_core:iron_ingot", ""},
		{"mcl_core:iron_ingot", "mcl_redstone:redstone", "mcl_core:iron_ingot"},
		{"", "mcl_core:iron_ingot", ""}
	}
})

mcl_compass.register_compass("compass_lodestone", {
	overrides = {
		description = S("Lodestone Compass"),
		_tt_help = S("Points to a lodestone"),
		_doc_items_longdesc = S("Lodestone compasses resemble regular compasses, but they point to a specific lodestone."),
		_doc_items_usagehelp = S("A Lodestone compass can be made from an ordinary compass by using it on a lodestone.  After becoming a lodestone compass, it always points to its linked lodestone, provided that they are in the same dimension.  If not in the same dimension, the lodestone compass spins randomly, similarly to a regular compass when outside the overworld.  A lodestone compass can be relinked with another lodestone."),
		inventory_image = "mcl_compass_compass_01.png^[colorize:purple:50",
		wield_image = "mcl_compass_compass_01.png^[colorize:purple:50",
		groups = { compass = 2, not_in_creative_inventory = 1 },
		_mcl_compass_update = update_lodestone_compass,
		_mcl_compass_img_fmt = "mcl_compass_compass_%02d.png^[colorize:purple:50",
	}
})

mcl_compass.register_compass("compass_recovery", {
	overrides = {
		description = S("Recovery Compass"),
		_tt_help = S("Points to your last death location"),
		_doc_items_longdesc = S("Recovery Compasses are compasses that point to your last death location"),
		_doc_items_usagehelp = S("Recovery Compasses always point to the location of your last death, in case you haven't died yet, it will just randomly spin around"),
		inventory_image = "mcl_compass_recovery_compass_01.png",
		wield_image = "mcl_compass_recovery_compass_01.png",
		groups = { compass = 3, rarity = 1 },
		_mcl_compass_update = update_recovery_compass,
		_mcl_compass_img_fmt = "mcl_compass_recovery_compass_%02d.png",
	}
})

core.register_craft({
	output = "mcl_compass:compass_recovery",
	recipe = {
		{"mcl_sculk:echo_shard","mcl_sculk:echo_shard", "mcl_sculk:echo_shard"},
		{"mcl_sculk:echo_shard", "mcl_compass:compass", "mcl_sculk:echo_shard"},
		{"mcl_sculk:echo_shard", "mcl_sculk:echo_shard", "mcl_sculk:echo_shard"}
	}
})

core.register_node("mcl_compass:lodestone",{
	description=S("Lodestone"),
	tiles = {
		"lodestone_top.png",
		"lodestone_bottom.png",
		"lodestone_side1.png",
		"lodestone_side2.png",
		"lodestone_side3.png",
		"lodestone_side4.png"
	},
	groups = {pickaxey=1, material_stone=1, deco_block=1, unmovable_by_piston = 1},
	_mcl_hardness = 3.5,
	sounds = mcl_sounds.node_sound_stone_defaults(),
	on_rightclick = function(pos, _, clicker, itemstack)
		local old_name = itemstack:get_name()
		local new_name = "mcl_compass:compass_lodestone"
		local str_pos = core.pos_to_string(pos)

		if core.get_item_group(old_name, "compass") == 1 then
			itemstack:set_name(new_name)
			itemstack:get_meta():set_string("pointsto", str_pos)

			awards.unlock(clicker:get_player_name(), "mcl:countryLode")

			local w_index = clicker:get_wield_index()
			local p_index = table.indexof(player_cache[clicker][old_name].inv_indexes, w_index)

			if p_index ~= -1 then
				table.remove(player_cache[clicker][old_name].inv_indexes, p_index)
				table.insert(player_cache[clicker][new_name].inv_indexes, w_index)
			end

			if not player_cache[clicker][new_name].last_frame[str_pos] then
				player_cache[clicker][new_name].last_frame[str_pos] = {}
			end

			p_index = table.indexof(player_cache[clicker][new_name].last_frame[str_pos], w_index)

			if p_index == -1 then
				table.insert(player_cache[clicker][new_name].last_frame[str_pos], w_index)
			end

			update_lodestone_compass(itemstack, clicker, w_index)
		end

		return itemstack
	end,
	on_construct = add_lodestone,
	on_destruct = remove_lodestone,
})

core.register_craft({
	output = "mcl_compass:lodestone",
	recipe = {
		{"mcl_core:stonebrickcarved","mcl_core:stonebrickcarved","mcl_core:stonebrickcarved"},
		{"mcl_core:stonebrickcarved", "mcl_core:iron_ingot", "mcl_core:stonebrickcarved"},
		{"mcl_core:stonebrickcarved", "mcl_core:stonebrickcarved", "mcl_core:stonebrickcarved"}
	}
})

local function treat_lodestone_compass_data(player, index, stack)
	local name = "mcl_compass:compass_lodestone"
	local pointsto = stack:get_meta():get_string("pointsto")

	if pointsto ~= "" then
		if not player_cache[player][name].last_frame[pointsto] then
			player_cache[player][name].last_frame[pointsto] = {}
		end

		local pos_cache = player_cache[player][name].last_frame[pointsto]

		if table.indexof(pos_cache, index) == -1 then
			table.insert(player_cache[player][name].last_frame[pointsto], index)
		end
	end
end

-- Keeping track of all compasses in the main inventory.
core.register_on_player_inventory_action(function(player, action, inventory, inventory_info)
	if action == "put" then
		local listname = inventory_info.listname
		local stack = inventory_info.stack
		local name = stack:get_name()

		if listname == "main" and core.get_item_group(name, "compass") > 0 then
			local index = inventory_info.index

			if table.indexof(player_cache[player][name].inv_indexes, index) == -1 then
				table.insert(player_cache[player][name].inv_indexes, index)
			end
			-- Dealing with the particularities of the lodestone compass.
			if name == "mcl_compass:compass_lodestone" then
				treat_lodestone_compass_data(player, index, stack)
			end
			-- Update the compass image immediately after it is added to the inventory.
			stack:get_definition()._mcl_compass_update(stack, player, index)
		end
	elseif action == "move" then
		local from_list = inventory_info.from_list
		local to_list = inventory_info.to_list

		if to_list == "main" then
			local from_index = inventory_info.from_index
			local to_index = inventory_info.to_index
			local from_stack = inventory:get_stack(from_list, from_index)
			local to_stack = inventory:get_stack(to_list, to_index)
			local name = to_stack:get_name()
			-- If no compass was moved, return.
			if core.get_item_group(name, "compass") == 0 then
				return
			end

			if table.indexof(player_cache[player][name].inv_indexes, to_index) == -1 then
				table.insert(player_cache[player][name].inv_indexes, to_index)
			end
			-- If the item in the old inventory slot is not a compass, remove it from the list.
			if core.get_item_group(from_stack:get_name(), "compass") == 0 then
				local index = table.indexof(player_cache[player][name].inv_indexes, from_index)

				table.remove(player_cache[player][name].inv_indexes, index)
			end
			-- Dealing with the particularities of the lodestone compass.
			if name == "mcl_compass:compass_lodestone" then
				treat_lodestone_compass_data(player, to_index, to_stack)

				local ts_pointsto = to_stack:get_meta():get_string("pointsto")
				local fs_pointsto = from_stack:get_meta():get_string("pointsto")

				if ts_pointsto ~= "" and fs_pointsto == "" then
					local pos_cache = player_cache[player][name].last_frame[ts_pointsto]

					if table.indexof(pos_cache, to_index) == -1 then
						table.insert(player_cache[player][name].last_frame[ts_pointsto], to_index)
					end
				end
			end
		end
	elseif action == "take" then
		local listname = inventory_info.listname
		local index = inventory_info.index
		local stack = inventory_info.stack
		local name = stack:get_name()
		local leftover_stack = inventory:get_stack(listname, index)
		-- Keeping fewer checks on a single line to avoid overly long lines.
		if listname == "main" and core.get_item_group(name, "compass") > 0 then
			-- If the entire compass stack has been removed, remove it from the list.
			if core.get_item_group(leftover_stack:get_name(), "compass") == 0 then
				local old_index = table.indexof(player_cache[player][name].inv_indexes, index)

				table.remove(player_cache[player][name].inv_indexes, old_index)
				-- Dealing with the particularities of the lodestone compass.
				if name == "mcl_compass:compass_lodestone" then
					local pointsto = stack:get_meta():get_string("pointsto")

					if pointsto ~= "" then
						local pos_cache = player_cache[player][name].last_frame[pointsto]
						local p_index = table.indexof(pos_cache, index)

						table.remove(player_cache[player][name].last_frame[pointsto], p_index)
					end
				end
			end
		end
	end
end)
-- Compatibility: Players who already had compasses in their inventory will have the meta updated.
core.register_on_joinplayer(function(player, last_login)
	-- If the player is new to the world, or an old player not
	-- registered in the cache, register them.
	if not last_login or not player_cache[player] then
		player_cache[player] = {}

		for _, name in pairs(registered_compasses) do
			player_cache[player][name] = {}
			player_cache[player][name].inv_indexes = {}
			-- Only the normal compass needs to be checked for this.
			if name == "mcl_compass:compass" then
				player_cache[player][name].compass_works = false
			end
			-- Dealing with the particularities of the lodestone compass.
			if name == "mcl_compass:compass_lodestone" then
				player_cache[player][name].last_frame = {}
			else
				player_cache[player][name].last_frame = nil
			end
		end
	else
		return
	end
	-- For old players who were not registered in the cache,
	-- account for all compasses in their inventory and register them in the cache.
	if last_login then
		local new_indexes = {}

		for _, name in pairs(registered_compasses) do
			new_indexes[name] = {}
		end

		local inv = player:get_inventory()

		for index, stack in pairs(inv:get_list("main")) do
			local name = stack:get_name()

			if core.get_item_group(name, "compass") > 0 then
				table.insert(new_indexes[name], index)
			end

			if name == "mcl_compass:compass_lodestone" then
				treat_lodestone_compass_data(player, index, stack)
			end
		end

		for name, indexes in pairs(new_indexes) do
			player_cache[player][name].inv_indexes = indexes
		end
	end
end)

local function clear_cache(player)
	for _, name in pairs(registered_compasses) do
		player_cache[player][name].inv_indexes = {}
		-- Dealing with the particularities of the lodestone compass.
		if name == "mcl_compass:compass_lodestone" then
			player_cache[player][name].last_frame = {}
		else
			player_cache[player][name].last_frame = nil
		end
	end
end

local function update_player_inventory(player)
	local inv = player:get_inventory()

	for index, stack in pairs(inv:get_list("main")) do
		local name = stack:get_name()

		if core.get_item_group(name, "compass") > 0 then
			if table.indexof(player_cache[player][name].inv_indexes, index) == -1 then
				table.insert(player_cache[player][name].inv_indexes, index)
			end

			if name == "mcl_compass:compass_lodestone" then
				treat_lodestone_compass_data(player, index, stack)
			end

			stack:get_definition()._mcl_compass_update(stack, player, index)
		end
	end
end

core.register_on_chatcommand(function(name, command, params)
	if command == "clear" or command == "clearinv" or command == "remove_player" then
		local p_table = {}

		for str in string.gmatch(params, "([^ ]+)") do
			table.insert(p_table, str)
		end

		if command == "remove_player" then
			name = p_table[1]
		end

		clear_cache(core.get_player_by_name(name))
	elseif command == "give" or command == "giveme" then
		local p_table = {}

		for str in string.gmatch(params, "([^ ]+)") do
			table.insert(p_table, str)
		end

		local itemstring

		if command == "give" then
			name = p_table[1]
			itemstring = p_table[2]
		else
			itemstring = p_table[1]
		end

		if core.get_item_group(itemstring, "compass") > 0 then
			-- core.after is necessary to ensure the inventory update runs only after
			-- the command has executed, rather than while it is running.
			core.after(0.1, function()
				update_player_inventory(core.get_player_by_name(name))
			end)
		end
	elseif command == "pulverize" then
		local player = core.get_player_by_name(name)
		local name = player:get_wielded_item():get_name()

		if core.get_item_group(name, "compass") > 0 then
			local wield_index = player:get_wield_index()
			local inv_index = table.indexof(player_cache[player][name].inv_indexes, wield_index)

			if inv_index ~= -1 then
				table.remove(player_cache[player][name].inv_indexes, inv_index)
			end
		end
	end
end)
-- In the event of the player's death, clear the cache and set recovery meta.
core.register_on_dieplayer(function(player)
	player:get_meta():set_string("mcl_compass:recovery_pos", core.pos_to_string(player:get_pos()))

	clear_cache(player)
end)
-- Update the compass image immediately after crafting.
core.register_on_craft(function(itemstack, player)
	local name = itemstack:get_name()
	if core.get_item_group(name, "compass") == 0 then
		return
	end

	itemstack:get_definition()._mcl_compass_update(itemstack, player)
end)
-- Update the image of the compass obtained as a dropped item.
core.register_on_item_pickup(function(itemstack, picker)
	if core.get_item_group(itemstack:get_name(), "compass") > 0 then
		core.after(0.1, function()
			update_player_inventory(picker)
		end)
	end
end)
