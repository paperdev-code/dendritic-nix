{
  inputs,
  lib,
  paths,
  ...
}:
let
  inherit (lib) mkOption optional types;
  stateDir = "/var/lib/autolith";

  environment = [
    "HOME=${stateDir}"
    "XDG_CONFIG_HOME=${stateDir}/config"
    "XDG_DATA_HOME=${stateDir}/data"
    "XDG_STATE_HOME=${stateDir}/state"
    "XDG_CACHE_HOME=${stateDir}/cache"
    "AUTOLITH_SITE_CONFIG_ROOT=/etc/autolith"
    "AUTOLITH_TELEMETRY=off"
    "DO_NOT_TRACK=1"
    "AUTOLITH_ONBOARDING=off"
    "AUTOLITH_BOOT_LINGER=off"
  ];

  writablePath = path: {
    inherit path;
    readonly = false;
  };
in
{
  modules.services.autolith.nixos =
    this@{ pkgs, ... }:
    let
      cfg = this.config.services.autolith;

      # note: bwrap permissions would conflict with the systemd sandbox,
      # thus it runs with --permissions full.
      wrapper = pkgs.writeShellScript "autolith-acp" ''
        : "''${AUTOLITH_ACP_TOKEN:?AUTOLITH_ACP_TOKEN is not set}"
        autolith start
        exec autolith acp \
          --http 127.0.0.1:${toString cfg.acpPort} \
          --token "$AUTOLITH_ACP_TOKEN" \
          --permissions full
      '';

      tmuxStart = pkgs.writeShellScript "autolith-tmux-start" ''
        set -eu
        tmux -S /run/autolith/tmux.sock new-session -d -s autolith autolith open
        tmux -S /run/autolith/tmux.sock server-access -aw nobody
        chmod 0660 /run/autolith/tmux.sock
      '';

      tmuxStop = pkgs.writeShellScript "autolith-tmux-stop" ''
        tmux -S /run/autolith/tmux.sock kill-server 2>/dev/null || true
      '';
    in
    {
      options.services.autolith = {
        package = mkOption {
          type = types.package;
          default = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.autolith;
        };

        acpPort = mkOption {
          type = types.port;
          default = 8737;
        };

        envFile = mkOption {
          type = types.nullOr types.path;
          default = "${stateDir}/env";
        };
      };

      config = {
        users.groups.autolith = { };

        users.users.autolith = {
          isSystemUser = true;
          group = "autolith";
          home = stateDir;
          createHome = false;
        };

        systemd.tmpfiles.rules = [
          "d ${stateDir} 0700 autolith autolith -"
          "d ${stateDir}/config 0700 autolith autolith -"
          "d ${stateDir}/data 0700 autolith autolith -"
          "d ${stateDir}/state 0700 autolith autolith -"
          "d ${stateDir}/cache 0700 autolith autolith -"
          "d ${stateDir}/workspace 0700 autolith autolith -"
        ];

        persistence.directories = [
          {
            directory = stateDir;
            user = "autolith";
            group = "autolith";
            mode = "0700";
          }
        ];

        environment.etc."autolith/init.lisp".source = paths.dotfile "autolith/init.lisp";

        systemd.services.autolith = {
          wantedBy = [ "multi-user.target" ];

          path = [
            cfg.package
            pkgs.bash
            pkgs.coreutils
            pkgs.git
            pkgs.openssl
          ];

          serviceConfig = {
            User = "autolith";
            Group = "autolith";

            WorkingDirectory = "${stateDir}/workspace";
            EnvironmentFile = optional (cfg.envFile != null) cfg.envFile;
            Environment = environment;
            ExecStart = wrapper;
            Restart = "on-failure";

            TimeoutStartSec = 900;
            RestrictAddressFamilies = [ "AF_INET" ];
            IPAddressAllow = [ "127.0.0.1" ];
            MemoryDenyWriteExecute = false;
          };

          hardening = {
            enable = true;
            directories = [
              (writablePath "${stateDir}/workspace")
              (writablePath "${stateDir}/config")
              (writablePath "${stateDir}/data")
              (writablePath "${stateDir}/state")
              (writablePath "${stateDir}/cache")
            ];
            files = [ "/etc/autolith/init.lisp" ];
          };
        };

        systemd.services.autolith-tmux = {
          wantedBy = [ "multi-user.target" ];
          after = [ "autolith.service" ];
          requires = [ "autolith.service" ];
          bindsTo = [ "autolith.service" ];
          partOf = [ "autolith.service" ];

          path = [
            cfg.package
            pkgs.bash
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.tmux
          ];

          hardening = {
            enable = true;
            directories = [
              "${stateDir}/workspace"
              (writablePath "${stateDir}/config")
              (writablePath "${stateDir}/data")
              (writablePath "${stateDir}/state")
              (writablePath "${stateDir}/cache")
            ];
            files = [ "/etc/autolith/init.lisp" ];
          };

          unitConfig.JoinsNamespaceOf = [ "autolith.service" ];

          serviceConfig = {
            Type = "oneshot";
            User = "autolith";
            Group = "autolith";

            Environment = environment;
            ExecStart = tmuxStart;
            ExecStop = tmuxStop;

            WorkingDirectory = "${stateDir}/workspace";
            RuntimeDirectory = "autolith";
            RemainAfterExit = true;
            TimeoutStartSec = 120;
            RestrictAddressFamilies = [
              "AF_UNIX"
              "AF_INET"
            ];
            IPAddressAllow = [ "127.0.0.1" ];
            MemoryDenyWriteExecute = false;
          };
        };
      };
    };
}
