#!/bin/sh
set -eu

source=$1
shift
scratch=$(mktemp -d)
trap 'rm -f "$scratch/send-close"; rmdir "$scratch"' EXIT
cc -std=c11 -Wall -Wextra "$source" -o "$scratch/send-close" -lX11
for test do
  timeout -k 2s 10s "$test" "$scratch/send-close"
done
