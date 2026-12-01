#!/bin/sh
# usage: runsnap.sh <tag> [poke lines file]
set -e
ACME=/nix/store/yxy8ksi5x1n849fxyfqld2v0c1zir8k3-acme-unstable-2021-11-05/bin/acme
VICE=/nix/store/104z0k67vx9yq9ax4pxpls0iddws01rx-vice-3.10/bin/x64sc
VPL=/nix/store/104z0k67vx9yq9ax4pxpls0iddws01rx-vice-3.10/share/vice/C64/colodore.vpl
$ACME --cpu 6510 --format cbm --vicelabels hyp.vicelabels -o hyperscreen.prg ../main.asm
USR=$(grep -i "updateSpriteRow" hyp.vicelabels | awk '{print $2}' | sed 's/C://')
TAG=$1
{ echo "break $USR"
  echo 'g $1000'
  echo 'clear 1'
  if [ -n "$2" ]; then cat "$2"; fi
  echo 'm d011 d012'
  echo 'm d016 d016'
  echo "scrsh \"/home/tina/git/c64-demos/hyperscreen/build/$TAG-1.png\" 2"
  i=1; while [ $i -le 160 ]; do echo g; i=$((i+1)); done
  echo 'm d001 d001'
  echo "scrsh \"/home/tina/git/c64-demos/hyperscreen/build/$TAG-2.png\" 2"
  i=1; while [ $i -le 60 ]; do echo g; i=$((i+1)); done
  echo 'm d001 d001'
  echo "scrsh \"/home/tina/git/c64-demos/hyperscreen/build/$TAG-3.png\" 2"
  echo quit; } > mon-$TAG.txt
rm -f $TAG-*.png mon-$TAG.log
timeout -s INT 120 $VICE -initbreak ready -warp -VICIIextpal -VICIIpalette $VPL -monlog -monlogname mon-$TAG.log -moncommands mon-$TAG.txt -autostart hyperscreen.prg >/dev/null 2>&1
python3 -c "
data=open('mon-$TAG.log','rb').read().decode('latin-1')
for l in data.split('\n'):
    if l.startswith('>C:'): print(repr(l[:56]))"
ls -la $TAG-*.png
