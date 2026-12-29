{
  pkgs,
  lib,
  inputs,
  outputs,
  config,
  ...
}:
{
  imports = [
    ./audio.nix
    ./boot.nix
    ./games.nix
    ./gl.nix
    ./locale.nix
    ./network.nix
    # ./nfs.nix
    ./nix.nix
    ./services.nix
    ./security.nix
    # ./beacon.nix
  ];
  environment = {
    loginShellInit = ''
      # Activate home-manager environment, if not already
      [ -d "$HOME/.nix-profile" ] || /nix/var/nix/profiles/per-user/$USER/home-manager/activate &> /dev/null
    '';
  };

  system.stateVersion = "22.05";

  # Allows users to allow others on their binds
  programs.fuse.userAllowOther = true;

  programs.dconf.enable = true;

  programs.nix-ld.enable = true;

  # programs.nix-ld = {
  #   enable = true;
  #   libraries = (pkgs.steam-run.fhsenv.args.multiPkgs pkgs) ++ [pkgs.curl];
  # };

  environment.systemPackages = with pkgs; [
    android-tools
    neovim-unwrapped
    pkgs.iptables # For sshuttle
  ];

  # networking.nftables.enable = true;

  # hardware.logitech.wireless.enable = true;
  # programs.solaar.enable = true;
}
