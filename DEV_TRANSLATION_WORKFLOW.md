# The Mineclonia Translation Maintenance Workflow

This document is for *maintainers* keeping Mineclonia's translations up to date.

**If you just want to translate, go to:** <https://translate.codeberg.org/projects/mineclonia/>

Translators translate in Weblate, not in this repository. Don't hand-edit
the `locale/*.po` files here — Weblate syncs them, so local edits will be
overwritten when Weblate next syncs its translations.

## Regenerating translations

Run, from the Mineclonia top level:

```sh
./tools/update-tr.sh
```

This is the whole regeneration step: it runs Luanti headlessly with the
translation-dumper mod (to collect computed strings such as `Cherry Log`),
then uses `xgettext`/`msgmerge` via `tools/update_locale_files.py` to
regenerate each existing `locale/template.pot` and merge it into that
mod's `locale/*.po` files. Commit the resulting changes.

Prerequisites: Luanti (5.10 or newer, per `game.conf`), Python 3, and GNU
gettext (`xgettext`, `msgmerge`). No other repositories are needed.

## Pushing new strings to Weblate

1. Make sure the game repository is clean.
2. Run `./tools/update-tr.sh` and commit the changes.
3. Push to the online repository.
4. Optionally, on the Weblate project page go to “Manage > Repository
   Maintenance” and click “Update” so new strings appear immediately.

Do this regularly, or whenever a major batch of strings is added or changed —
not just before a release — so translators have time to react. Spot-check a
Weblate component afterwards to confirm the change landed.

## Pulling translations back

Usually done when preparing a release:

1. Make sure the game repository is clean.
2. On Weblate, go to “Manage > Repository Maintenance” and click “Commit”
   (skip if there are 0 pending commits).
3. `git pull weblate main`
4. Do a quick in-game test.

No conversion step is needed: the `.po` files are the format Luanti loads.

## Writing translatable strings

Mark strings with `S("This string can be translated")` (see the Luanti modding
docs). Some mods compute strings from fragments, e.g. `mcl_trees` builds
`Cherry Log` from a `readable_name` passed by `mcl_cherry_blossom`; the
dumper above collects these automatically into that mod's `.pot`. A mod may
override another mod's computed string by passing a translated `S(...)`
itself (e.g. `mcl_bamboo` passes `S("Block of Bamboo")`).

Guidelines, since many languages inflect words by gender/number of other
words or use different constructions entirely:

- Never construct a new string from already-translated parts; parameters are
  fine for stats in longer descriptions, but not for short item/node names.
- Take care with strings mentioning an unknown number of items, as many
  languages phrase those differently.

Before a release, check Weblate for placeholder errors (`@1`, `@2`, …) —
translators commonly drop one, losing information for the player. Fix
errors in Weblate; blank out strings in languages you don't speak rather
than guessing.
