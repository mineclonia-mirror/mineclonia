--For translator

local S = core.get_translator(core.get_current_modname())

-- Calcite
core.register_node("mcl_amethyst:calcite",{
    description = S("Calcite"),
    _doc_items_longdesc = S("Calcite can be found as part of amethyst geodes."),
    tiles = {"mcl_amethyst_calcite_block.png"},
    groups = {pickaxey = 1, building_block = 1, stonecuttable = 1},
    sounds = mcl_sounds.node_sound_stone_defaults(),
    _mcl_hardness = 0.75,
})

--Calcite Pillar
core.register_node("mcl_amethyst:calcite_pillar",{
    description = S("Calcite Pillar"),
    tiles = {"mcl_amethyst_calcite_top_pillar.png", "mcl_amethyst_calcite_top_pillar.png", "mcl_amethyst_calcite_side_pillar.png"},
    sounds = mcl_sounds.node_sound_stone_defaults(),
    paramtype2 = "facedir",
    on_place = mcl_util.rotate_axis,
    on_rotate = screwdriver.rotate_3way,
    is_ground_content = false,
    groups = {pickaxey = 1, building_block = 1},
    _mcl_hardness = 0.75,
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite"},
})

--Polished Calcite

core.register_node("mcl_amethyst:calcite_polished",{
    description = S("Polished Calcite"),
    tiles = {"mcl_amethyst_calcite_polished.png"},
    sounds = mcl_sounds.node_sound_stone_defaults(),
    is_ground_content = false,
    groups = {pickaxey = 1, building_block = 1, stonecuttable = 1},
    _mcl_hardness = 0.75,
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite"},
})

--Polished Calcite Bricks

core.register_node("mcl_amethyst:calcite_brick_polished",{
    description = S("Polished Calcite Bricks"),
    tiles = {"mcl_amethyst_calcite_brick_polished.png"},
    sounds = mcl_sounds.node_sound_stone_defaults(),
    paramtype2 = "facedir",
    on_place = mcl_util.rotate_axis,
    on_rotate = screwdriver.rotate_3way,
    is_ground_content = false,
    groups = {pickaxey = 1, building_block = 1, stonecuttable = 1},
    _mcl_hardness = 0.75,
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite"}, {"mcl_amethyst:calcite_polished"},
})

--crafting recipes
core.register_craft({
    output = "mcl_amethyst:calcite_pillar 2",
    recipe = {
        {"mcl_amethyst:calcite"},
        {"mcl_amethyst:calcite"},
    }
})

core.register_craft({
    output = "mcl_amethyst:calcite_polished 4",
    recipe = {
        {"mcl_amethyst:calcite", "mcl_amethyst:calcite"},
        {"mcl_amethyst:calcite", "mcl_amethyst:calcite"},
    }
})

core.register_craft({
    output = "mcl_amethyst:calcite_brick_polished 4",
    recipe = {
        {"mcl_amethyst:calcite_polished", "mcl_amethyst:calcite_polished"},
        {"mcl_amethyst:calcite_polished", "mcl_amethyst:calcite_polished"},
    }
})

-- Stairs and slabs
mcl_stairs.register_stair_and_slab("calcite", {
    baseitem = "mcl_amethyst:calcite",
    description_stair = S("Calcite Stairs"),
    description_slab = S("Calcite Slab"),
    overrides = {
        _mcl_stonecutter_recipes = {"mcl_amethyst:calcite"}
    },
})
mcl_stairs.register_stair_and_slab("calcite_polished", {
    baseitem = "mcl_amethyst:calcite_polished",
    description_stair = S("Polished Calcite Stairs"),
    description_slab = S("Polished Calcite Slab"),
    overrides = {
        _mcl_stonecutter_recipes = {"mcl_amethyst:calcite", "mcl_amethyst:calcite_polished"}
    },
})
mcl_stairs.register_stair_and_slab("calcite_brick_polished", {
    baseitem = "mcl_amethyst:calcite_brick_polished",
    description_stair = S("Polished Calcite Brick Stairs"),
    description_slab = S("Polished Calcite Brick Slab"),
    overrides = {
        _mcl_stonecutter_recipes = {"mcl_amethyst:calcite", "mcl_amethyst:calcite_polished", "mcl_amethyst:calcite_brick_polished"}
    },
})

-- Walls
mcl_walls.register_wall_def("mcl_amethyst:wall", {
    description = S("Calcite Wall"),
    source = "mcl_amethyst:calcite",
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite"},
})
mcl_walls.register_wall_def("mcl_amethyst:polishedwall", {
    description = S("Polished Calcite Wall"),
    source = "mcl_amethyst:calcite_polished",
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite", "mcl_amethyst:calcite_polished"},
})
mcl_walls.register_wall_def("mcl_amethyst:polishedbrickwall", {
    description = S("Polished Calcite Brick Wall"),
    source = "mcl_amethyst:calcite_brick_polished",
    _mcl_stonecutter_recipes = {"mcl_amethyst:calcite", "mcl_amethyst:calcite_polished", "mcl_amethyst:calcite_brick_polished"},
})


