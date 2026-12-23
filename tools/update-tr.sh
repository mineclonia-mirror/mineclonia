#!/bin/bash

# assumes to be started in mineclonia top level directory and that luanti,
# python3 and GNU gettext (xgettext, msgmerge) are available

tools/generate_translation_strings/generate.sh tools/update_locale_files.py
