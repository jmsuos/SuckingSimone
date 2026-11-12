#!/bin/bash
# Start Sucking Simone (als gewone gebruiker; vraagt zelf om je wachtwoord waar nodig)
cd "$(dirname "$(readlink -f "$0")")" || exit 1
exec python3 suckingsimone.py "$@"
