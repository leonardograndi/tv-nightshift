#!/bin/zsh
launchctl bootout "gui/$(id -u)/local.tv-nightshift" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/local.tv-nightshift.plist" "$HOME/.local/bin/tv-nightshift"
echo "removido"
