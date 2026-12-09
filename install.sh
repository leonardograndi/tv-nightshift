#!/bin/zsh
# Compila e instala o tv-nightshift como LaunchAgent (inicia no login).
set -e
cd "$(dirname "$0")"
BIN="$HOME/.local/bin/tv-nightshift"
PLIST="$HOME/Library/LaunchAgents/local.tv-nightshift.plist"
mkdir -p "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
clang -O2 -fobjc-arc -framework Foundation -framework CoreGraphics tv-nightshift.m -o "$BIN"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.tv-nightshift</string>
  <key>ProgramArguments</key><array><string>$BIN</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardErrorPath</key><string>/tmp/tv-nightshift.log</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)/local.tv-nightshift" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "instalado: $BIN (agente local.tv-nightshift)"
