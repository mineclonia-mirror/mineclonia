local S = core.get_translator(core.get_current_modname())
mcl_clock = {}

local clock_frames = 64
local image_fmt = "mcl_clock_clock_%02d.png"
local player_cache = {}
local clock_images = {}
-- The first and last element of clock_images are the same. This is to
-- accomodate for `core.get_timeofday` returning values in [0, 1], where
-- the value `0` and `1` indicate the same time.
for i = 0, clock_frames do
	local frame = (i + (clock_frames / 2) - 1) % clock_frames
	clock_images[i] = string.format(image_fmt, frame)
end

-- Random clock spinning tick in seconds.
-- Increase if there are performance problems.
local spin_timer_tick = 0.1
local spin_timer = 0
local spin_velocity = 1

local random_frame = math.random(1, clock_frames)
local current_frame = 0

-- This timer makes sure the clocks get updated from time to time regardless of time_speed,
-- just in case some clocks in the world go wrong.
local force_clock_update_timer = 0

core.register_globalstep(function(dtime)
	spin_timer = spin_timer + dtime
	if spin_timer >= spin_timer_tick then
		random_frame = (random_frame + spin_velocity) % clock_frames
		spin_timer = 0
	end
	force_clock_update_timer = force_clock_update_timer + dtime
	local new_frame = math.round(clock_frames * core.get_timeofday())
	if current_frame == new_frame and force_clock_update_timer < 1 then
		return
	end
	force_clock_update_timer = 0
	current_frame = new_frame
end)

local function get_clock_image_frame(player)
	-- Clocks do not work in certain zones.
	if not player_cache[player:get_player_name()].clock_works then
		return random_frame
	end

	return current_frame
end

local function update_clock_image(stack, image)
	local meta = stack:get_meta()

	meta:set_string("inventory_image", image)
	meta:set_string("wield_image", image)
end

mcl_player.register_globalstep(function(player, dtime)
	local player_name = player:get_player_name()
	local cache = player_cache[player_name]
	local indexes = cache.inv_indexes
	-- If there are no clocks in the inventory, return.
	if #indexes == 0 then
		return
	end

	local clock_works = cache.clock_works
	local last_frame = cache.last_frame
	-- If the new frame is the same as the frame already shown on the clock, return.
	-- It need to check `clock_works` to ensure consistent functionality in dimensions
	-- where the clock does not work.
	if clock_works and last_frame == current_frame then
		return
	end
	-- Caching clock_works. It needs to be cached before get_clock_image_frame is called.
	player_cache[player_name].clock_works = mcl_worlds.clock_works(player:get_pos())

	local frame = get_clock_image_frame(player)
	local inv = player:get_inventory()
	-- Caching the new frame.
	player_cache[player_name].last_frame = frame

	for _, index in pairs(indexes) do
		local stack = inv:get_stack("main", index)
		local name = stack:get_name()
		-- Compat to update inventories - aliases do not do this.
		if core.get_item_group(name, "clock") > 0 and name ~= "mcl_clock:clock" then
			stack:set_name("mcl_clock:clock")
		end

		update_clock_image(stack, clock_images[frame])

		inv:set_stack("main", index, stack)
	end
end)

core.register_craftitem("mcl_clock:clock", {
	description = S("Clock"),
	_tt_help = S("Displays the time of day in the Overworld"),
	_doc_items_longdesc = S("Clocks are tools which shows the current time of day in the Overworld."),
	_doc_items_usagehelp = S("The clock contains a rotating disc with a sun symbol (yellow disc) and moon symbol and a little “pointer” which shows the current time of day by estimating the real position of the sun and the moon in the sky. Noon is represented by the sun symbol and midnight is represented by the moon symbol."),
	inventory_image = clock_images[0],
	groups = { tool=1, clock = 1, disable_repair=1 },
	wield_image = "",
	_on_entity_step = function(self, dtime, _)
		self._clock_timer = (self._clock_timer or 0) - dtime
		if self._clock_timer > 0 then return end
		self._clock_timer = 5
		-- Caching clock_works.
		self._clock_works = mcl_worlds.clock_works(self.object:get_pos())
		-- If the new frame is the same as the frame already shown on the clock, return.
		-- It need to check `clock_works` to ensure consistent functionality in dimensions
		-- where the clock does not work.
		if self._clock_works and self._last_frame == current_frame then
			return
		end
		local frame = not self._clock_works and random_frame or current_frame
		-- Caching last_frame.
		self._last_frame = frame
		local stack = ItemStack("mcl_clock:clock")
		local m = stack:get_meta()
		m:set_string("inventory_image", clock_images[frame])
		m:set_string("wield_image", clock_images[frame])
		self.object:set_properties({wield_item = stack:to_string()})
	end
})

core.register_craft({
	output = "mcl_clock:clock",
	recipe = {
		{"", "mcl_core:gold_ingot", ""},
		{"mcl_core:gold_ingot", "mcl_redstone:redstone", "mcl_core:gold_ingot"},
		{"", "mcl_core:gold_ingot", ""}
	}
})
-- Keeping track of all clocks in the main inventory.
core.register_on_player_inventory_action(function(player, action, inventory, inventory_info)
	local player_name = player:get_player_name()
	local indexes = table.copy(player_cache[player_name].inv_indexes)

	if action == "put" then
		local listname = inventory_info.listname
		local stack = inventory_info.stack

		if listname == "main" and stack:get_name() == "mcl_clock:clock" then
			local index = inventory_info.index

			if table.indexof(indexes, index) == -1 then
				table.insert(indexes, index)
			end
			-- Update the clock image immediately after it is added to the inventory.
			update_clock_image(stack, clock_images[get_clock_image_frame(player)])
		end
	elseif action == "move" then
		local from_list = inventory_info.from_list
		local to_list = inventory_info.to_list

		if to_list == "main" then
			local from_index = inventory_info.from_index
			local to_index = inventory_info.to_index
			local from_stack = inventory:get_stack(from_list, from_index)
			local to_stack = inventory:get_stack(to_list, to_index)
			-- If no clock was moved, return.
			if to_stack:get_name() ~= "mcl_clock:clock" then
				return
			end

			if table.indexof(indexes, to_index) == -1 then
				table.insert(indexes, to_index)
			end
			-- If the item in the old inventory slot is not a clock, remove it from the list.
			if from_stack:get_name() ~= "mcl_clock:clock" then
				table.remove(indexes, table.indexof(indexes, from_index))
			end
		end
	elseif action == "take" then
		local listname = inventory_info.listname
		local stack = inventory_info.stack
		local index = inventory_info.index
		local leftover_stack = inventory:get_stack(listname, index)
		-- Keeping fewer checks on a single line to avoid overly long lines.
		if listname == "main" and stack:get_name() == "mcl_clock:clock" then
			-- If the entire clock stack has been removed, remove it from the list.
			if leftover_stack:get_name() ~= "mcl_clock:clock" then
				table.remove(indexes, table.indexof(indexes, inventory_info.index))
			end
		end
	end

	player_cache[player_name].inv_indexes = indexes
end)
-- Compatibility: Players who already had clocks in their inventory will have the meta updated.
core.register_on_joinplayer(function(player, last_login)
	local player_name = player:get_player_name()
	-- If the player is new to the world, or an old player not
	-- registered in the cache, register them.
	if not last_login or not player_cache[player_name] then
		player_cache[player_name] = {}
		player_cache[player_name].last_frame = nil
		player_cache[player_name].inv_indexes = {}
	else
		-- For all players that joins the server.
		player_cache[player_name].clock_works = mcl_worlds.clock_works(player:get_pos())
		return
	end
	-- For old players who were not registered in the cache,
	-- account for all timepieces in their inventory and register them in the cache.
	if last_login then
		local new_indexes = {}
		local inv = player:get_inventory()

		for index, stack in pairs(inv:get_list("main")) do
			if stack:get_name() == "mcl_clock:clock" then
				table.insert(new_indexes, index)
			end
		end

		player_cache[player_name].inv_indexes = new_indexes
	end
end)

local function clear_cache(player_name)
	player_cache[player_name].last_frame = nil
	player_cache[player_name].inv_indexes = {}
end

local function update_player_inventory(player_name)
	local player = core.get_player_by_name(player_name)
	local inv = player:get_inventory()

	for index, stack in pairs(inv:get_list("main")) do
		if stack:get_name() == "mcl_clock:clock" then
			update_clock_image(stack, clock_images[get_clock_image_frame(player)])

			if table.indexof(player_cache[player_name].inv_indexes, index) == -1 then
				table.insert(player_cache[player_name].inv_indexes, index)
			end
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

		clear_cache(name)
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

		if itemstring == "mcl_clock:clock" then
			-- core.after is necessary to ensure the inventory update runs only after
			-- the command has executed, rather than while it is running.
			core.after(0.1, function()
				update_player_inventory(name)
			end)
		end
	elseif command == "pulverize" then
		local player = core.get_player_by_name()
		local wielded_item = player:get_wielded_item()

		if wielded_item:get_name() == "mcl_clock:clock" then
			local wield_index = player:get_wield_index()
			local inv_index = table.indexof(player_cache[name].inv_indexes, wield_index)

			if inv_index ~= -1 then
				table.remove(player_cache[name].inv_indexes, inv_index)
			end
		end
	end
end)
-- In the event of the player's death, clear the cache.
core.register_on_dieplayer(function(player)
	clear_cache(player:get_player_name())
end)
-- Update the clock image immediately after crafting.
core.register_on_craft(function(itemstack, player)
	if itemstack:get_name() ~= "mcl_clock:clock" then
		return
	end

	update_clock_image(itemstack, clock_images[get_clock_image_frame(player)])
end)
-- Update the image of the clock obtained as a dropped item
core.register_on_item_pickup(function(itemstack, picker)
	if itemstack:get_name() == "mcl_clock:clock" then
		local player_name = picker:get_player_name()

		core.after(0.1, function()
			update_player_inventory(player_name)
		end)
	end
end)
