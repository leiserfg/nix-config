# This file defines two overlays and composes them
{ inputs, ... }:
let
  # This one brings our custom packages from the 'pkgs' directory
  additions = final: _prev: import ../pkgs { pkgs = final; };

  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = final: prev:
    let
      wcn6855Amss = final.fetchurl {
        url = "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/20261124/ath11k/WCN6855/hw2.0/amss.bin";
        hash = "sha256-4Ssj3cS40tKhCmUaXW/c0A9g/K6ITSz12tF2JyEfzf0=";
      };
    in
    {
      # Copy from the cached output rather than using symlinkJoin:
      # firmwareCompression needs regular files in lib/firmware.
      linux-firmware = final.runCommand "${prev.linux-firmware.name}-wcn6855-fix" {
        inherit (prev.linux-firmware) version meta;
      } ''
        mkdir -p "$out/lib"
        cp -a ${prev.linux-firmware}/lib/firmware "$out/lib/firmware"

        firmwareDir="$out/lib/firmware/ath11k/WCN6855/hw2.0"
        mkdir -p "$firmwareDir"
        chmod u+w "$firmwareDir"
        rm -f "$firmwareDir/amss.bin"
        cp ${wcn6855Amss} "$firmwareDir/amss.bin"
      '';
    };
in
inputs.nixpkgs.lib.composeManyExtensions [
  additions
  modifications
]
