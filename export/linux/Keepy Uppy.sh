#!/bin/sh
printf '\033c\033]0;%s\a' Keepy Uppy
base_path="$(dirname "$(realpath "$0")")"
"$base_path/Keepy Uppy.x86_64" "$@"
