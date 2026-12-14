#!/bin/bash
# Store pictures with Raycast's own Window Capture (Settings, Advanced), saved to metadata/.
# Full screen pictures in shots/ only show what happened on the runner.
D="$HOME/Desktop/KovaPDF demo"; mkdir -p "$D" shots metadata; cp .github/mac-shots/*.pdf "$D/"
APP=/Applications/Raycast.app
shot() { screencapture -x "shots/$1.png" || true; }
ui() { /tmp/ui "$@"; }
swiftc -O .github/mac-shots/ui.swift -o /tmp/ui && ui trusted

echo '== first-run setup'
shot 09-setup-0
cliclick c:1538,841; sleep 3
cliclick kp:return; sleep 3
for i in 3 4 5 6 7 8 9 10; do cliclick c:1418,841; sleep 3; done
cliclick c:318,84; sleep 3; shot 09-setup-closed
cliclick kp:esc; sleep 2

echo '== about this Raycast'
defaults read $APP/Contents/Info.plist CFBundleShortVersionString
strings -a $APP/Contents/MacOS/Raycast | grep -i 'windowcapture\|window capture\|window_capture\|save to metadata' | sort -u | cut -c1-200 | head -60
defaults read com.raycast.macos | cut -c1-160 | grep -i 'hotkey\|capture\|develop'

echo '== settings, Advanced, Window Capture'
open -a Raycast; sleep 3; ui key 43 cmd; sleep 5; shot 40-settings
ui windows; ui dump | head -60
ui click Advanced; sleep 3; shot 41-advanced
ui dump | head -220
echo '-- row'; ui row 'Window Capture'
# the hotkey field is the last control on that line; record Control Option Command W
ui clickrow 'Window Capture'; sleep 2; shot 42-recording
ui key 13 ctrl opt cmd; sleep 2; shot 43-hotkey-set; ui row 'Window Capture'
ui key 13 cmd; sleep 2

# capture NAME: press the hotkey, tick Save to Metadata, save
capture() {
  echo "== capture $1"; shot "$1-before"
  ui key 13 ctrl opt cmd; sleep 4; shot "$1-window-capture"
  ui windows; ui dump | head -80
  ui click 'Save to Metadata' && sleep 1 && shot "$1-ticked"
  cliclick kp:return; sleep 4; shot "$1-after"
  ls -la metadata
  cliclick kp:esc; sleep 1
}

open -a Raycast; sleep 3; cliclick "t:KovaPDF"; sleep 3; capture 1-root
cliclick kp:esc kp:esc kp:esc; sleep 2

echo "$D/Offer letter (signed).pdf" > /tmp/kova-shot-file
open 'raycast://extensions/kovapdf/kovapdf/verify-signature'; sleep 5; cliclick c:960,410; sleep 6
cliclick c:960,440; sleep 1
if [ -n "$KEY" ]; then cliclick "t:$KEY" > /dev/null; else echo 'no key secret'; fi
cliclick kd:cmd kp:return ku:cmd; sleep 15; capture 2-signed
cliclick kp:esc kp:esc kp:esc; sleep 2

echo "$D/Team memo.pdf" > /tmp/kova-shot-file
open 'raycast://extensions/kovapdf/kovapdf/verify-signature'; sleep 4; cliclick c:960,410; sleep 12; capture 3-unsigned

for f in metadata/*.png; do sips -g pixelWidth -g pixelHeight "$f"; done
