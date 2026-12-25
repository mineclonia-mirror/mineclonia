mcl_player = {
	registered_globalsteps = {},
	registered_globalsteps_slow = {},
	players = {},
}

local tpl_playerinfo = {
	textures = { "character.png", "blank.png", "blank.png" },
	model = "",
	animation = "",
	sneak = false,
	visible = true,
	attached = false,
	elytra = {active = false, rocketing = 0, riptide = 0},
	is_pressing_jump = {},
	lastPos = nil,
	swimDistance = 0,
	jump_cooldown = -1,	-- Cooldown timer for jumping, we need this to prevent the jump exhaustion to increase rapidly
	vel_yaw = nil,
	is_swimming = false,
	nodes = {},
	inventory_formspecs = {},
	joinplayer_done = false, --will be set to true in _mcl_autogroup (last mod) on_joinplayer
}

local nodeinfo_pos = { --offset positions of the "nodeinfo" nodes.
	stand =       vector.new(0, -0.1, 0),
	stand_below = vector.new(0, -1.1, 0),
	head =        vector.new(0, 1.4, 0),
	head_top =    vector.new(0, 1.9, 0),
	feet =        vector.new(0, 0.2, 0),
}
mcl_player.node_offsets = nodeinfo_pos

-- Minetest bug: get_bone_position() returns all zeros vectors.
-- Workaround: call set_bone_position() one time first.
-- (Set in on_joinplayer)
local bone_start_positions = {
	Head_Control =            vector.new(0, 6.75, 0),
	Arm_Right_Pitch_Control = vector.new(0, 0, 0),
	Arm_Left_Pitch_Control =  vector.new(0, 0, 0),
	Body_Control =            vector.new(0, 6.75, 0),
}

for k, _ in pairs(nodeinfo_pos) do
	tpl_playerinfo.nodes[k] = ""
end

local player_fake = {} --maps player to fake_player for quick access

local slow_gs_timer = 0.5

-- Bumped once per globalstep; snapshot caches are keyed by it so every step
-- sees fresh values without eagerly querying the player.
local step_epoch = 0

-- Snapshot getters are copied at most once per step and served from the
-- cache afterwards. Everything else - notably the reference-returning
-- get_inventory and get_meta - is forwarded to the real player on every
-- call so references never go stale.
local snapshot_funcs = {
	get_pos = true,
	get_wielded_item = true,
	get_properties = true,
	get_player_name = true,
	get_velocity = true,
	get_look_horizontal = true,
	get_look_vertical = true,
}

local function create_fake_player(player)
	local obj =table.merge(tpl_playerinfo, {
		inventory_formspecs = {},
		nodes = {},
		player = player,
		cache = {},
		cached = {},
		_mcl_player_proxy = true,
	})

	function obj:get(f, ...)
		if type(self.player[f]) ~= "function" then
			return
		end
		if snapshot_funcs[f] and self.cached[f] == step_epoch then
			return self.cache[f]
		end
		local v = self.player[f](self.player, ...)
		if snapshot_funcs[f] then
			self.cache[f] = v
			self.cached[f] = step_epoch
		end
		return v
	end

	setmetatable(obj, {
		__index = function(self, k)
			if type(self.player[k]) == "function" then
				if k:sub(1,4) == "set_" and type(self.player["get_"..k:sub(5)]) == "function" then
					--a set_ through the proxy makes the paired get_ recompute on its next use
					self.cached["get_"..k:sub(5)] = nil
				end
				return function(_, ...)
					return self:get(k, ...)
				end
			end
			return self.player[k]
		end,
	})
	return obj
end

function mcl_player.get_player(name_or_obj)
	if type(name_or_obj) == "string" then
		return player_fake[core.get_player_by_name(name_or_obj)]
	end
	if not name_or_obj._mcl_player_proxy then
		return player_fake[name_or_obj]
	end
	return name_or_obj
end

function mcl_player.real(obj)
	return mcl_player.players[obj] and mcl_player.players[obj].player or obj
end

-- The cached player is a view of a real player, not a pipeworks-style fake
-- player, so it deliberately does not set is_fake_player: guards like
-- core.do_item_eat or the awards triggers must treat it as the real player
-- it represents. Use this to detect the cached player itself.
function mcl_player.is_proxy(obj)
	return type(obj) == "table" and obj._mcl_player_proxy == true
end

core.register_on_joinplayer(function(player)
	local fp = create_fake_player(player)
	mcl_player.players[fp] = fp
	mcl_player.players[player] = fp --WIP: temp to prevent crashes ... remove this one
	player_fake[player] = fp
	player:get_inventory():set_size("hand", 1)
	for bone, pos in pairs(bone_start_positions) do
		mcl_util.set_bone_position(player, bone, pos, vector.zero())
	end
end)

core.register_on_leaveplayer(function(player)
	local pl = player_fake[player]
	mcl_player.players[pl.fake_player] = nil
	player_fake[player] = nil
end)

core.register_allow_player_inventory_action(function(_, action, _, inventory_info)
	local from = inventory_info.from_list
	local to = inventory_info.to_list
	if from == "hand" then
		if action == "move" then return 0 end
		if action == "take" then return 0 end
	end
	if to == "hand" then
		if action == "move" then return 0 end
		if action == "put" then return 0 end
	end
end)

local function node_ok(pos, fallback)
	local node = core.get_node_or_nil(pos)
	if node and node.name and core.registered_nodes[node.name] then
		return node.name
	end
	return fallback or "air"
end

function mcl_player.register_globalstep(func)
	table.insert(mcl_player.registered_globalsteps, func)
end

function mcl_player.register_globalstep_slow(func)
	table.insert(mcl_player.registered_globalsteps_slow, func)
end
-- TODO: remove this function, it does the
local connected_player_cache = {}

local iterator_idx
local iterator_coordtype

local function connected_players_iterator ()
	local player
	repeat
		player = connected_player_cache[iterator_idx]
		if not player then
			return nil
		end
		iterator_idx = iterator_idx + 1
	until player[1]:is_valid ()
	return mcl_player.get_player(player), player[iterator_coordtype]
end

function mcl_player.iterate_connected_players (attached)
	iterator_idx = 1
	iterator_coordtype = attached and 3 or 2
	return connected_players_iterator
end

-- Check each player and run callbacks
core.register_globalstep(function(dtime)
	step_epoch = step_epoch + 1
	connected_player_cache = {}
	for player in mcl_util.connected_players() do
		if mcl_player.players[player] then
			for _, func in pairs(mcl_player.registered_globalsteps) do
				func(player_fake[player], dtime)
			end
		end
		table.insert (connected_player_cache, {
			player,
			player:get_pos (),
			mcl_attachments.get_attachment_pos (player),
		})
	end

	slow_gs_timer = slow_gs_timer - dtime
	if slow_gs_timer > 0 then return end
	slow_gs_timer = 0.5
	for player in mcl_util.connected_players() do
		if mcl_player.players[player] then
			for _, func in pairs(mcl_player.registered_globalsteps_slow) do
				func(player, dtime)
			end
			mcl_player.players[player].lastPos = player:get_pos()
		end
	end
end)

--cache nodes near the player according to offsets defined above
mcl_player.register_globalstep(function(player)
	local pos = player:get_pos()
	local nodes = mcl_player.players[player].nodes

	for k, v in pairs(nodeinfo_pos) do
		nodes[k] = node_ok(vector.add(pos, v))
	end
end)

mcl_player.register_globalstep_slow(function(player)
	-- Is player suffocating inside node? (Only for solid full opaque cube type nodes
	-- without group disable_suffocation=1)
	-- if swimming, check the feet node instead, because the head node will be above the player when swimming
	local ndef = core.registered_nodes[mcl_player.players[player].nodes.head]
	if mcl_player.players[player].is_swimming
		or mcl_serverplayer.in_singleheight_pose (player) then
		ndef = core.registered_nodes[mcl_player.players[player].nodes.feet]
	end
	if ndef
	and (ndef.walkable == nil or ndef.walkable == true)
	and (ndef.collision_box == nil or ndef.collision_box.type == "regular")
	and (ndef.node_box == nil or ndef.node_box.type == "regular")
	and (ndef.groups.disable_suffocation ~= 1)
	and (ndef.groups.opaque == 1)
	and (mcl_player.players[player].nodes.head ~= "ignore")
	-- Check privilege, too
	and (not core.check_player_privs(player:get_player_name(), {noclip = true})) then
		if player:get_hp() > 0 then
			mcl_util.deal_damage(player, 1, {type = "in_wall"})
		end
	end
end)

-- Change the fall damage dealt depending on the block the player landed on or leaping status effect
mcl_damage.register_modifier(function(obj, damage, reason)
	if obj:is_player () and mcl_serverplayer.is_csm_capable (obj) then
		return
	end
	if reason.type == "fall" then
		local pos = obj:get_pos()
		local node = core.get_node(pos)
		local velocity = obj:get_velocity() or obj:get_player_velocity() or {x=0,y=-10,z=0}
		local v_axis_max = math.max(math.abs(velocity.x), math.abs(velocity.y), math.abs(velocity.z))
		local step = {x = velocity.x / v_axis_max, y = velocity.y / v_axis_max, z = velocity.z / v_axis_max}
		for _ = 1, math.ceil(v_axis_max/5)+1 do -- trace at least 1/5 of the way per second
			if not node or node.name == "ignore" then
				core.get_voxel_manip():read_from_map(pos, pos)
				node = core.get_node(pos)
			end
			if node then
				if core.get_item_group(node.name, "water") ~= 0 then
					return 0
				elseif node.name == "mcl_portals:portal_end" then
					if mcl_portals and mcl_portals.end_teleport then
						mcl_portals.end_teleport(obj)
					end
					return 0
				elseif node.name == "mcl_core:cobweb" then
					return 0
				elseif node.name == "mcl_core:vine" then
					return 0
				elseif node.name == "mcl_powder_snow:powder_snow" then
					return 0
				end
			end
			pos = vector.add(pos, step)
			node = core.get_node(pos)
		end
		return damage - mcl_potions.get_effect_level(obj, "leaping") --damage is reduced by 1 per level of leaping effect
	end
end, -200)

function mcl_player.player_knockback (player, hitter, dir, tool_capabilities, damage)
	local knockback = 1

	if hitter and hitter:is_valid() then
		local wielditem = mcl_util.get_wielditem (hitter)
		knockback = knockback
			+ mcl_enchanting.get_enchantment (wielditem,
							  "knockback")
		knockback = knockback
			+ mcl_util.get_additional_knockback (hitter)
	end

	-- Throwables should always deal knockback.
	-- https://minecraft.wiki/w/Knockback_(mechanic)
	if tool_capabilities
		and (tool_capabilities.damage_groups.snowball_vulnerable
			or tool_capabilities.damage_groups.egg_vulnerable) then
		damage = 1
	end

	if mcl_shields and hitter and hitter:is_valid() then
		local reason = {
			type = hitter:is_player() and "player" or "mob",
			direct = hitter,
		}
		if mcl_shields.can_block(player, nil, reason) then
			return
		end
	end

	if damage > 0 then
		local amount_of_netherite_pieces = 0
		local armor_list = player:get_inventory():get_list("armor")

		for _, piece in pairs(armor_list) do
			if core.get_item_group(piece:get_name(), "armor_netherite") > 0 then
				amount_of_netherite_pieces = amount_of_netherite_pieces + 1
			end
		end

		local velocity = player:get_velocity ()
		local standing
			= velocity.y < 0.2 and velocity.y > -0.2 -- Very dubious test.
		local knockback
			= mcl_util.calculate_knockback (
				velocity,
				knockback * 0.5 * (1 - (amount_of_netherite_pieces * 0.1)),
				0,
				standing,
				dir.x,
				dir.z
			)
		if not mcl_serverplayer.is_csm_capable (player) then
			local delta = vector.subtract (knockback, velocity)
			player:add_velocity (delta)
		else
			mcl_serverplayer.send_knockback (player, knockback)
		end
	end
end

core.register_on_punchplayer(function(player, hitter, time_from_last_punch, tool_capabilities, dir, damage)
	-- This section borrowed from Minetest.
	if player:get_hp() == 0 then
		return -- RIP
	end

	if hitter and hitter:is_valid() then
		-- Server::handleCommand_Interact() adds eye offset to
		-- one but not the other so the direction is slightly
		-- off, calculate it ourselves
		dir = vector.subtract(player:get_pos(), hitter:get_pos())
	end
	local d = vector.length(dir)
	if d ~= 0.0 then
		dir = vector.divide(dir, d)
	end

	mcl_player.player_knockback (player, hitter, dir, tool_capabilities, damage)
end)

-- Each player's influence on this metric is cumulative with those of
-- others.  register_globalstep_slow is unsuitable because these
-- global variables must only be reset once.

local old_gametime = nil
local gametime_timeout = 1

core.register_globalstep (function (dtime)
		local increment_by
		gametime_timeout = gametime_timeout + dtime
		if gametime_timeout < 1 then
			return
		end
		gametime_timeout = 0
		-- Respect time_speed.
		local gametime = math.floor (core.get_timeofday () * 24000)
		if not old_gametime then
			old_gametime = gametime
			return
		end
		if gametime < old_gametime then
			-- Wraparound.
			increment_by = 24000 - old_gametime + gametime
		else
			increment_by = gametime - old_gametime
		end
		old_gametime = gametime
		for player in mcl_util.connected_players () do
			local pos = player:get_pos ()
			mcl_worlds.tick_chunk_inhabited_time (pos, player, increment_by)
		end
end)

function mcl_player.set_inventory_formspec (player, formspec, priority)
	local playerdata = mcl_player.players[player]
	if not playerdata then -- The player has already left.
		return
	end
	local formspecs = playerdata.inventory_formspecs
	formspecs[priority] = formspec
	local best, priority

	for k, formspec in pairs (formspecs) do
		if not best or k > priority then
			best = formspec
			priority = k
		end
	end
	if best then
		player:set_inventory_formspec (best)
	end
end

-- On the touch UI some items (e.g. food) need to have their touch interaction
-- overridden to 'short_dig_long_place', because they require the "place" action
-- to be sustained for their interaction (e.g. eating). The consequence is that
-- these items can't be used for digging and a short tap will cause a "punch"
-- interaction instead of the place "interaction" with the default touch
-- interaction setting. The first problem can't be solved, but for nodes that
-- use the default on_punch the short tap interaction of items marked with
--   _mcl_emulate_rightclick = true
-- gets reinterpreted as a "place" interaction.
local default_node_punch = core.node_punch
function core.node_punch(pos, node, player, pointed_thing)
	local pname = player:get_player_name ()
	local pinfo = core.get_player_window_information (pname)
	if pinfo and pinfo.touch_controls then
		local itemstack = player:get_wielded_item ()
		local itemdef = itemstack:get_definition ()
		if itemdef and itemdef._mcl_emulate_rightclick then
			if pointed_thing and pointed_thing.type == "node" then
				local meta = core.get_meta (pos)
				local fs = meta:get_string ("formspec")
				if fs ~= "" then
					core.show_formspec(pname, node.name, fs)
				end
			end
			local rc = mcl_util.call_on_rightclick (itemstack, player, pointed_thing)
			if rc then
				player:set_wielded_item(rc)
			end
		end
	end
	default_node_punch(pos, node, player, pointed_thing)
end

local modpath = core.get_modpath(core.get_current_modname())
dofile(modpath.."/animations.lua")
dofile(modpath.."/settings.lua")
dofile(modpath.."/compat.lua")
