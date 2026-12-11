local S = core.get_translator(core.get_current_modname())

local function set_eternal_fire(above, under, anode, uname, player)
	local fire_nodes = {"mcl_fire:eternal_fire", "mcl_blackstone:soul_fire"}
	local fire_group = core.get_item_group(uname, "eternal_fire_base")
	local fire = fire_nodes[fire_group]
	-- Conditional retained to avoid unnecessary use of a new group in the soul_* nodes
	if fire and core.get_item_group(uname, "soul_block") > 0 then
		fire = "mcl_blackstone:soul_fire"
	end
	if anode.name == "air" and fire and above.y > under.y then
		core.set_node(above, {name = fire})
	else
		mcl_fire.set_fire({type = "node", above = above, under = under}, player, false)
	end
end

-- Flint and Steel
core.register_tool("mcl_fire:flint_and_steel", {
	description = S("Flint and Steel"),
	_tt_help = S("Starts fires and ignites blocks"),
	_doc_items_longdesc = S("Flint and steel is a tool to start fires and ignite blocks."),
	_doc_items_usagehelp = S("Rightclick the surface of a block to attempt to light a fire in front of it or ignite the block. A few blocks have an unique reaction when ignited."),
	inventory_image = "mcl_fire_flint_and_steel.png",
	stack_max = 1,
	groups = { tool = 2, flint_and_steel = 1, enchantability = -1, offhand_item = 1 },
	on_place = function(itemstack, user, pointed_thing)
		-- Use pointed node's on_rightclick function first, if present
        local new_stack = mcl_util.call_on_rightclick(itemstack, user, pointed_thing)
		if new_stack then
			return new_stack
		end
		-- Check protection
		local above = pointed_thing.above
		local under = pointed_thing.under
		local player_name = user:get_player_name()
		if core.is_protected(under, player_name) then
			core.record_protection_violation(under, player_name)
			return itemstack
		end
		local anode = core.get_node(above)
		local unode = core.get_node(under)
		local idef = itemstack:get_definition()
		core.sound_play(
			"fire_flint_and_steel",
			{pos = above, gain = 0.5, max_hear_distance = 8},
			true
		)
		local used = false
		if pointed_thing.type == "node" then
			local uname = unode.name
			local udefs = core.registered_nodes[uname]
			if udefs and udefs._on_ignite then
				if not user:get_player_control().sneak then
					local overwrite = udefs._on_ignite(user, pointed_thing)
					if not overwrite then
						mcl_fire.set_fire(pointed_thing, user, false)
					end
				else
					set_eternal_fire(above, under, anode, uname, user)
				end
			else
				set_eternal_fire(above, under, anode, uname, user)
			end
			used = true
		end
		if itemstack:get_count() == 0 and idef.sound and idef.sound.breaks then
			core.sound_play(idef.sound.breaks, {pos=user:get_pos(), gain=0.5}, true)
		end
		if (not core.is_creative_enabled(user:get_player_name())) and used == true then
			itemstack:add_wear_by_uses(mcl_util.calculate_durability(itemstack))
		end
		return itemstack
	end,
	_dispense_into_walkable = true,
	_on_dispense = function(stack, _, droppos, dropnode, _)
		-- Ignite air
		if dropnode.name == "air" then
			core.set_node(droppos, {name="mcl_fire:fire"})
			if not core.is_creative_enabled("") then
				stack:add_wear(65535/65) -- 65 uses
			end
		-- Ignite TNT
		elseif dropnode.name == "mcl_tnt:tnt" then
			mcl_tnt.ignite(droppos)
			if not core.is_creative_enabled("") then
				stack:add_wear(65535/65) -- 65 uses
			end
		-- Ignite Campfire
		elseif core.get_item_group(dropnode.name, "campfire") ~= 0 then
			core.set_node(droppos, {name=dropnode.name.."_lit"})
			if not core.is_creative_enabled("") then
				stack:add_wear(65535/65) -- 65 uses
			end
		end
		return stack
	end,
	sound = { breaks = "default_tool_breaks" },
	_mcl_uses = 65,
	_placement_def = {
		inherit = "node_defaults",
		["mobs_mc:creeper"] = "default",
		["mobs_mc:creeper_charged"] = "default",
	},
})

core.register_craft({
	type = "shapeless",
	output = "mcl_fire:flint_and_steel",
	recipe = { "mcl_core:iron_ingot", "mcl_core:flint"},
})
