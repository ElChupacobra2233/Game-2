#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../../game"
godot --audio-driver Dummy --script ../tools/qa/capture.gd -- "$@"
