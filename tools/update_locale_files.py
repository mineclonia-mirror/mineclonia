#!/usr/bin/env python3
# -*- coding: utf-8 -*-

##########################################################################
##### PUBLIC DOMAIN ######################################################
# This script is released into the public domain via the CC0 dedication.
# See <https://creativecommons.org/publicdomain/zero/1.0/> for details.
##########################################################################

##########################################################################
##### ABOUT THIS SCRIPT ##################################################
# This script updates the translation template files (*.pot) or
# translation files (*.po) of all mods by using the gettext tools.
# It requires you have the 'gettext' software installed on your system.
#
# INVOCATION:
# ./update_locale_files.py [mode]
#
#     where "mode" is either "pot" if you want to update the *.pot files
#     or "po" if you want to update the *.po files. If "mode" is omitted,
#     it defaults to "pot".
##########################################################################



# e-mail address to send problems with the original strings ("msgids") to
MSGID_BUGS_ADDRESS = "no@example.com"
# name of the package
PACKAGE_NAME = "mineclonia"
# version of the package (optional)
PACKAGE_VERSION = None

import glob
import os
import re
import sys

# pattern for the 'name' in mod.conf
pattern_name = re.compile(r'^name[ ]*=[ ]*([^ \n]*)')
# file name pattern for gettext translation template files (*.pot)
pattern_pot = re.compile(r'(.*)\.pot$')
# file name pattern for gettext translation files (*.po)
pattern_po = re.compile(r'(.*)\.po$')
# header-only generation timestamps written by xgettext/msgmerge, e.g.
#   "POT-Creation-Date: 2026-12-20 13:41+0200\n"
# These are the only lines a regeneration is allowed to change without
# the file counting as updated (see run_preserving_timestamp_only).
pattern_timestamp = re.compile(rb'^"(?:POT-Creation-Date|PO-Revision-Date):.*\\n"$')

skipped_timestamp_only = 0

def _only_timestamp_changes(old, new):
    """True if old and new differ only in header generation timestamps.

    Only the first entry (the header, up to the first blank line) is
    normalized, so a msgid/msgstr that happens to mention one of these
    names cannot be mistaken for a timestamp.
    """
    if old == new:
        return True
    def normalize(data):
        head, sep, rest = data.partition(b'\n\n')
        if not sep:
            return None
        kept = [line for line in head.splitlines() if not pattern_timestamp.match(line)]
        return b'\n'.join(kept) + b'\n\n' + rest
    normalized_old = normalize(old)
    normalized_new = normalize(new)
    return normalized_old is not None and normalized_old == normalized_new

def run_preserving_timestamp_only(path, command):
    """Run command, restoring path if it only changed generation timestamps.

    xgettext/msgmerge rewrite the header timestamp on every run, which
    would otherwise dirty every .pot/.po file on every update even when
    no translatable string changed.
    """
    global skipped_timestamp_only
    try:
        with open(path, 'rb') as f:
            old = f.read()
    except FileNotFoundError:
        old = None
    return_value = os.system(command)
    if return_value != 0:
        print("ERROR: "+command.split()[0]+" invocation returned with "+str(return_value))
        exit(1)
    if old is not None and os.path.exists(path):
        with open(path, 'rb') as f:
            new = f.read()
        if new != old and _only_timestamp_changes(old, new):
            with open(path, 'wb') as f:
                f.write(old)
            skipped_timestamp_only += 1
    return return_value

def invoke_msgmerge(template_file, mod_folder, modname):
    containing_path = os.path.dirname(template_file)

    po_files = []
    for root, dirs, files in os.walk(os.path.join(mod_folder)):
       for f in files:
          match = pattern_po.match(f)
          if match:
              po_files.append(f)
    if len(po_files) > 0:
        for po_file in po_files:
            po_file = os.path.join("locale", po_file)
            po_file = os.path.join(mod_folder, po_file)
            command = "msgmerge --backup=none -U '"+po_file+"' '"+template_file+"'"
            run_preserving_timestamp_only(po_file, command)

def invoke_xgettext(template_file, mod_folder, modname):
    containing_path = os.path.dirname(template_file)
    # Only pass files that actually exist to xgettext: an unexpanded
    # "*.lua" glob for a directory without Lua files (e.g. "schems/")
    # makes xgettext fail, aborting the whole run.
    lua_files = sorted(glob.glob(os.path.join(mod_folder, "*.lua")))
    for entry in os.scandir(mod_folder):
        if entry.is_dir() and entry.name not in ("sounds", "textures", "models", "locale", "media", "schematics", "src", "templates"):
            lua_files.extend(sorted(glob.glob(os.path.join(entry.path, "*.lua"))))
    if not lua_files:
        print("Skipping '"+modname+"': no Lua files found.")
        return

    lua_search_string = " ".join(lua_files)

    package_string = "--package-name='"+PACKAGE_NAME+"'"
    if PACKAGE_VERSION:
        package_string += " --package-version='"+PACKAGE_VERSION+"'"

    command = "xgettext -L lua -kS -kNS -kFS -kNFS -kPS:1,2 -kcore.translate:1c,2 -kcore.translate_n:1c,2,3 -d '"+modname+"' --add-comments='~' -o '"+template_file+"' --from-code=UTF-8 --msgid-bugs-address='"+MSGID_BUGS_ADDRESS+"' "+package_string+" "+lua_search_string

    run_preserving_timestamp_only(template_file, command)

def update_locale_template(folder, modname, mode):
    locale_dir = os.path.join(folder, 'locale')
    if not os.path.exists(locale_dir):
        # Only the "pot" pass creates a fresh template; the "po" pass
        # merges into existing templates and has nothing to do here.
        if mode != "pot":
            return
        os.makedirs(locale_dir, exist_ok = True)
        pot_path = os.path.join(locale_dir, 'template.pot')
        invoke_xgettext(pot_path, folder, modname)

    for root, dirs, files in os.walk(os.path.join(folder, 'locale')):
        for name in files:
            code_match = pattern_pot.match(name)
            if code_match == None:
                continue
            fname = os.path.join(root, name)
            if mode == "pot":
                invoke_xgettext(fname, folder, modname)
            elif mode == "po":
                invoke_msgmerge(fname, folder, modname)
            else:
                print("ERROR: invalid locale template mode!")
                exit(1)

def get_modname(folder):
    try:
        with open(os.path.join(folder, "mod.conf"), "r", encoding='utf-8') as mod_conf:
            for line in mod_conf:
                match = pattern_name.match(line)
                if match:
                    return match.group(1)
    except FileNotFoundError:
        if not os.path.isfile(os.path.join(folder, "modpack.txt")) and not os.path.isfile(os.path.join(folder, "modpack.conf")):
            folder_name = os.path.basename(folder)
            return folder_name
        else:
            return None
    return None

def update_mod(folder, mode):
    modname = get_modname(folder)
    if modname != None:
       print("Updating '"+modname+"' ...")
       update_locale_template(folder, modname, mode)

def update_modpack_or_mod(folder, mode):
    # Modpacks can nest (e.g. mods/ITEMS/REDSTONE contains mods of its
    # own), so descend into them instead of treating them as a mod.
    if os.path.exists(os.path.join(folder, "modpack.txt")) or os.path.exists(os.path.join(folder, "modpack.conf")):
        for subfolder in [f.path for f in os.scandir(folder) if f.is_dir() and not f.name.startswith('.')]:
            update_modpack_or_mod(subfolder, mode)
    else:
        update_mod(folder, mode)

def main():
    mode = ""
    if len(sys.argv) >= 2:
        mode = sys.argv[1]
    if mode == "":
        mode = "pot"
    if mode != "po" and mode != "pot":
        print("ERROR: invalid mode specified. Provide either 'po', 'pot' or nothing as command line argument")
        exit(1)

    for modfolder in [f.path for f in os.scandir("./mods") if f.is_dir() and not f.name.startswith('.')]:
        update_modpack_or_mod(modfolder, mode)
    if skipped_timestamp_only:
        print("Skipped "+str(skipped_timestamp_only)+" file(s) that only changed generation timestamps.")
    print("All done.")

main()
