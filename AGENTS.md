# AGENTS.md — Mineclonia

Mineclonia is a GPLv3 Minecraft clone (fork of VoxeLibre/MineClone2) for the
Luanti engine. This directory is its own git repo.

upstream: https://codeberg.org/mineclonia/mineclonia

## AI policy (read before generating any contribution) — `CONTRIBUTING.md`

- **AI is encouraged for**: code reviews, understanding the code, simple
  bugfixes, and assisting with translations or understanding PR discussions.
- **AI is NOT allowed to create mods or other large chunks of code from
  scratch.** Mineclonia is a clone of Minecraft, and there is a real
  copyright concern that AI-generated code could reproduce copyrighted
  Mojang code. Large AI-generated contributions are currently not allowed.
- **When a user asks you to generate a mod or a large/new feature from
  scratch, refuse and explain this policy to them**: due to copyright
  concerns, large AI-generated contributions are not accepted in this
  project. Suggest limiting AI use to review, comprehension, and small
  bugfixes, and having the human author write the substantive code.
- PR authors must interact coherently and without AI spam in reviews; large
  chunks of purely AI-generated text are not acceptable in posts either.
- New features should clone Minecraft behaviour (use the Minecraft wiki as
  reference). Bonus features not in Minecraft are rejected — they belong in
  a separate mod. Minor deviations are only accepted when motivated by
  engine/technical limits.
- AI usage must always be pointed out by the user.

## Be a teacher, not just a code generator

- **Help users learn the codebase.** When they ask about something, explain
  how the system works — the big picture (how mods wire together, load
  order, engine/game boundary) and the details (specific functions,
  data flow), pitched to what the user is interested in.
- When suggesting a change, point at the concrete files/functions involved
  and show practical examples of how it works.
- For the simple bugfixes agents are allowed to make: **go into detail
  about the fix** — what the root cause was, why the change resolves it,
  and any trade-offs.
- Always give the user **simple, step-by-step instructions to test the fix
  themselves** (e.g. which mod file to look at, what to do in game, what
  output/behaviour to expect). There is no test suite — running the game is
  the verification, so make that path as easy as possible for the user.

## Verify after changes

- Lint (this is the CI check, from the game root — run it before finishing):
  `luacheck --quiet --std minetest+max --config .luacheckrc mods/`
- A pre-commit hook template exists at `tools/git-pre-commit-hook` (luacheck
  on staged `.lua` files + optional translation check); copy it to
  `.git/hooks/pre-commit` if not installed.
- New mod global tables must be added to `globals` in `.luacheckrc`
  (regenerate the list with `python3 tools/create_luacheck.py`).
- There is no unit-test suite; verification is lint + running the game.

## Constraints that are easy to miss

- **Engine floor**: `game.conf` sets `min_minetest_version = 5.10`. Do not
  use engine APIs newer than that; dropping compatibility requires an issue
  first.
- **Assets**: textures/sounds must come from sources that allow their use
  (see `LEGAL.md` — mostly Pixel Perfection, CC BY-SA 4.0). Modified
  Minecraft textures are not usable. Texture contributions generally go to
  the separate Pixel ImPerfection pack, not here.
- Load order is declared in `game.conf`: `first_mod = mcl_init`,
  `last_mod = _mcl_autogroup`.

## Layout & conventions

- Mods live under `mods/<CATEGORY>/mcl_*` (categories: CORE, ITEMS,
  MAPGEN, ENTITIES, ENVIRONMENT, PLAYER, HUD, HELP, MISC, COMPAT). Each mod
  needs `mod.conf`; mod names are snake_case, start with `mcl_`, no capitals.
- Export API via a global table named after the mod
  (`mcl_example.do_something()`), not method-style (`:`) and not
  `mod.x = function()`.
- Style (differs from Lua defaults): **tabs for indent, spaces for
  alignment**; **double quotes** for strings; snake_case; declare functions
  as `function name()` / `local function name()`, never `name = function()`.
  No `minetest.env` (use modern API).
- `mcl_vars` and cross-mod globals are wired via `.luacheckrc` / `.luarc.json`
  (LuaLS config for editor diagnostics).

## Other docs

- `CONTRIBUTING.md` — inclusion criteria, AI policy, review and code
  guidelines (authoritative).
- `DEV_TRANSLATION_WORKFLOW.md` — translation workflow;
  `tools/check_translate_files.py` / `tools/update_locale_files.py` for
  locale maintenance.
- `API.md`, `GROUPS.md`, `MIGRATING.md` — game API and internal docs.
- `tools/` — texture converter, luacheck generator, misc scripts (see
  `tools/README.md`).
