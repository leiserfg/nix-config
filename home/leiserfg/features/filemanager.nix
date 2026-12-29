{
  pkgs,
  myPkgs,
  ...
}:
{
  home.packages = [
    pkgs.luciole
    pkgs.tree
  ];
  home.file.".local/share/luciole/scripts/send-to-telegram".source =
    pkgs.writeShellScript "send-to-telegram" ''
      Telegram -sendpath "$@"
    '';

  xdg.portal = {
    extraPortals = [ pkgs.luciole ];
    config.common = {
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };
  };
}
