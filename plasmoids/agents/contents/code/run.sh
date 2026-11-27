#!/bin/bash
# run.sh <shell command>: run a command with the Omarchy agent scripts the widget uses.
source "$(dirname "$0")/env.sh"
exec bash -c "$1"
