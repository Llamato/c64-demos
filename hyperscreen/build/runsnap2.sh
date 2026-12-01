#!/bin/sh
# usage: runsnap2.sh <prg> <tag> — snapshot at first frame + frame ~160 + ~220
set -e
VICE=/nix/store/104z0k67vx9yq9ax4pxpls0iddws01rx-vice-3.10/bin/x64sc
VPL=/nix/store/104z0k67vx9yq9ax4pxpls0iddws01rx-vice-3.10/share/vice/C64/colodore.vpl
USR=$(grep -i "updateSpriteRow" "lab$2.vicelabels" | awk '{print $2}' | sed 's/C://')
PRG=$1; TAG=$2
{ echo "break $USR"; echo 'g $1000'; echo 'clear 1'
  echo "scrsh \"/home/tina/git/c64-demos/hyperscreen/build/$TAG-1.png\" 2"
  i=1; while [ $i -le 160 ]; do echo g; i=$((i+1)); done
  echo "scrsh \"/home/tina/git/c64-demos/hyperscreen/build/$TAG-2.png\" 2"
  echo quit; } > monv-$TAG.txt
rm -f $TAG-*.png
timeout -s INT 90 $VICE -initbreak ready -warp -VICIIextpal -VICIIpalette $VPL -monlog -monlogname monv-$TAG.log -moncommands monv-$TAG.txt -autostart $PRG >/dev/null 2>&1
ls -la $TAG-*.png
