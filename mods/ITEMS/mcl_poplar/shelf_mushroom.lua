local function shelf_mushroom_on_place(itemstack, placer, pointed_thing)
	if pointed_thing.type ~= "node" then
		return itemstack
	end

	local rc = mcl_util.call_on_rightclick(itemstack, placer, pointed_thing)
	if rc then return rc end

	local above = pointed_thing.above
	local under = pointed_thing.under
	local node = core.get_node(under)

	if core.get_item_group(node.name, "solid") <= 0 or core.get_node(above).name ~= "air" then
		return itemstack
	end

	local dir = vector.direction(above, under)
	local param2 = core.dir_to_fourdir(dir)

	core.set_node(above, {name = itemstack:get_name(), param2 = param2})

	if not core.is_creative_enabled(placer:get_player_name()) then
		itemstack:take_item()
	end

	return itemstack
end

local shelf_mushroom_tpl = {
	drawtype = "nodebox",
	paramtype = "light",
	paramtype2 = "4dir",
	propagate_light = true,
	groups = {
		dig_by_piston = 1, dig_by_water = 1, destroy_by_lava_flow = 1, stew_mushroom = 1,
		bouncy = 75, fall_damage_add_percent=-50, compostability = 65, unsticky = 1,
		flammable = 1, fire_encouragement = 60, fire_flammability = 100, attached_node = 2,
		handy = 1
	},
	node_placement_prediction = "",
	on_place =  shelf_mushroom_on_place,
	_mcl_hardness = 0
}

core.register_node("mcl_poplar:shelf_mushroom", table.merge(shelf_mushroom_tpl, {
	description = "Shelf mushroom",
	tiles = {
		"mcl_poplar_shelf_mushroom_top.png", "mcl_poplar_shelf_mushroom_bottom.png",
		"mcl_poplar_shelf_mushroom_side.png^[transformFX", "mcl_poplar_shelf_mushroom_side.png",
		"mcl_poplar_shelf_mushroom_back.png", "mcl_poplar_shelf_mushroom_front.png",
	},
	node_box = {
		type = "fixed",
		fixed = {
			{
				5/16, 3/16, 8/16,
				-5/16, 1/16, 1/16
			},
			{
				3/16, 1/16, 8/16,
				-3/16, 0/16, 4/16
			},
		}
	},
	_on_bone_meal = function(itemstack, placer, pointed_thing, pos, node)
		core.swap_node(pos, {name = "mcl_poplar:shelf_mushroom_big", param2 = node.param2})
		return true
	end,
}))

core.register_node("mcl_poplar:shelf_mushroom_big", table.merge(shelf_mushroom_tpl ,{
	description = "Big Shelf Mushroom",
	tiles = {
		"mcl_poplar_shelf_mushroom_big_top.png", "mcl_poplar_shelf_mushroom_big_bottom.png",
		"mcl_poplar_shelf_mushroom_big_side.png^[transformFX", "mcl_poplar_shelf_mushroom_big_side.png",
		"mcl_poplar_shelf_mushroom_big_back.png", "mcl_poplar_shelf_mushroom_big_front.png",
	},
	groups = table.merge(shelf_mushroom_tpl.groups, {not_in_creative_inventory = 1}),
	drop = "mcl_poplar:shelf_mushroom 2",
	node_box = {
		type = "fixed",
		fixed = {
			{
				7/16, 3/16, 8/16,
				-7/16, 0/16, -2/16
			},
			{
				4/16, 0/16, 8/16,
				-4/16, -2/16, 2/16
			},
		}
	}
}))
