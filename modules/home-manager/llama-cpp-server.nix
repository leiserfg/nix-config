{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.services.llama-cpp-server;
  iniFormat = pkgs.formats.iniWithGlobalSection { };
  bindHost = if cfg.host == "localhost" then "127.0.0.1" else cfg.host;
  listenAddress =
    if lib.hasInfix ":" bindHost then
      "[${bindHost}]:${toString cfg.port}"
    else
      "${bindHost}:${toString cfg.port}";

  presetFile =
    if builtins.isPath cfg.presets then
      cfg.presets
    else if builtins.isAttrs cfg.presets then
      iniFormat.generate "llama-cpp-preset.ini" (
        cfg.presets
        // {
          globalSection = cfg.presets.globalSection // {
            version = 1;
          };
        }
      )
    else
      pkgs.writeText "llama-cpp-preset.ini" cfg.presets;

  llamaServerCommand = pkgs.writeShellScript "llama-cpp-server-start" ''
    exec ${
      lib.escapeShellArgs [
        "${cfg.package}/bin/llama-server"
        "--host"
        "127.0.0.1"
        "--port"
        (toString cfg.backendPort)
        "--models-preset"
        (toString presetFile)
      ]
    }
  '';
in
{
  options.services.llama-cpp-server = {
    enable = mkEnableOption "the llama.cpp server and its on-demand socket proxy";

    package = mkOption {
      type = types.package;
      default = pkgs.llama-cpp;
      defaultText = lib.literalExpression "pkgs.llama-cpp";
      description = "The package providing llama-server.";
    };

    presets = mkOption {
      type = types.oneOf [
        types.str
        types.path
        iniFormat.type
      ];
      default = { };
      description = ''
        Contents for the llama.cpp model preset file. A string is written as-is,
        a path is used directly, and an attribute set is rendered using the
        llama.cpp INI preset structure. For attribute sets, specify `sections`;
        the global `version = 1` entry is added automatically. Values must be
        INI scalars; use strings for values such as `on` or inline JSON.
      '';
    };

    host = mkOption {
      type = types.str;
      default = "localhost";
      description = "IP address on which the socket proxy listens; `localhost` selects the IPv4 loopback address.";
    };

    port = mkOption {
      type = types.port;
      default = 9931;
      description = "Port on which the socket proxy listens.";
    };

    backendPort = mkOption {
      type = types.port;
      default = 9932;
      description = "Loopback-only port used by llama-server behind the proxy.";
    };

    idleTimeout = mkOption {
      type = types.ints.positive;
      default = 15 * 60;
      description = "Seconds without socket activity before the proxy exits and llama-server is stopped.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.port != cfg.backendPort;
        message = "services.llama-cpp-server.port and backendPort must differ.";
      }
    ];

    systemd.user.services.llama-cpp-server = {
      Unit = {
        Description = "llama.cpp server (on-demand)";
        StopWhenUnneeded = true;
      };
      Service = {
        Type = "exec";
        ExecStart = toString llamaServerCommand;
        Restart = "on-failure";
      };
    };

    systemd.user.services.llama-cpp-server-proxy = {
      Unit = {
        Description = "Socket proxy for llama.cpp server";
        Requires = [ "llama-cpp-server.service" ];
        After = [ "llama-cpp-server.service" ];
      };
      Service = {
        ExecStart = "${pkgs.systemd}/lib/systemd/systemd-socket-proxyd --exit-idle-time=${toString cfg.idleTimeout} 127.0.0.1:${toString cfg.backendPort}";
      };
    };

    systemd.user.sockets.llama-cpp-server = {
      Unit.Description = "On-demand socket for llama.cpp server";
      Socket = {
        ListenStream = listenAddress;
        Service = "llama-cpp-server-proxy.service";
      };
      Install.WantedBy = [ "sockets.target" ];
    };
  };
}
