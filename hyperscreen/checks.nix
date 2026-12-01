{
  pkgs,
  cbmNix,
  drvname,
  drv,
  ...
}:
let
  # a headless vice, same as cbmNix's test infrastructure
  vice-headless = pkgs.vice.overrideAttrs (old: {
    configureFlags = [
      "--enable-headlessui"
      "--disable-pdf-docs"
    ];
  });
in
{
  # The demo must reach its main loop and keep running its raster
  # interrupt routine. The sprite row update routine at .updateSpriteRow
  # is entered exactly once per frame, and the frame counter in X
  # increments every time. Stopping there three times and seeing X = 01,
  # 02 and 03 proves the raster interrupt chain and the animation are
  # alive.
  animationRuns =
    let
      monitorCommandsFile = pkgs.writeTextFile {
        name = "moncommands.txt";
        text = ''
          load_labels "${drv}/${drvname}.vicelabels"
          break .updateSpriteRow
          g $1000
          g
          g
          g
          quit
        '';
      };
    in
    pkgs.runCommand "hyperscreen-animation-runs" { } ''
      mkdir -p home/.config/vice home/.cache/vice home/.local/state/vice
      export HOME=$PWD/home
      timeout 120 ${vice-headless}/bin/x64sc \
        -initbreak ready \
        -warp \
        -sounddev dummy \
        -moncommands ${monitorCommandsFile} \
        -autostart ${drv}/${drvname}.prg \
        > monitor.log 2>&1 || true
      sed -e 's/\x1b\[[0-9;]*m//g' monitor.log > clean.log
      cat clean.log
      grep -q 'X:01' clean.log
      grep -q 'X:02' clean.log
      grep -q 'X:03' clean.log
      mkdir -p $out
      touch $out/passed
    '';
}
