#!/bin/sh
printf '\033c\033]0;%s\a' Skeleton Go UP
base_path="$(dirname "$(realpath "$0")")"
"$base_path/NumbersGoUp.x86_64" "$@"
