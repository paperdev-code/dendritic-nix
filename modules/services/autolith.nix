{
  inputs,
  lib,
  paths,
  ...
}:
let
  inherit (lib) mkOption optional types;

  namespace = "autolith";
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
          --http 10.79.0.2:${toString cfg.acpPort} \
          --token "$AUTOLITH_ACP_TOKEN" \
          --permissions full
      '';

      # note: wait for autolith to start the world server; otherwise the
      # TUI would spawn one in its own cgroup.
      tmuxPre = pkgs.writeShellScript "autolith-tmux-preflight" ''
        set -eu
        for _ in $(seq 1 60); do
          autolith status 2>/dev/null | grep -q "world server PID" && exit 0
          sleep 1
        done
        exit 1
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
        environment.systemPackages = [ pkgs.tmux ];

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

        services.network-namespaces.${namespace} = {
          hostAddress = "10.79.0.1";
          address = "10.79.0.2";
          hostInterface = "veth-autolith";
          namespaceInterface = "eth-autolith";
        };

        # accept replies to host-initiated proxy connections,
        # drop new connections from the namespace to the host.
        networking.nftables.tables.autolith-input = {
          family = "inet";
          content = ''
            chain input {
              type filter hook input priority filter; policy accept;
              ct state established,related accept
              iifname "veth-autolith" drop
            }
          '';
        };

        systemd.services.autolith = {
          network-namespace = namespace;
          network-namespace-allow = [ "10.79.0.1" ];
          hardening = true;

          wantedBy = [ "multi-user.target" ];
          path = [
            cfg.package
            pkgs.bash
            pkgs.coreutils
            pkgs.git
            pkgs.openssl
            pkgs.cacert
          ];

          serviceConfig = {
            User = "autolith";
            Group = "autolith";
            UMask = "0077";
            WorkingDirectory = "${stateDir}/workspace";
            EnvironmentFile = optional (cfg.envFile != null) cfg.envFile;
            Environment = environment;
            ExecStart = wrapper;
            Restart = "on-failure";
            TimeoutStartSec = 900;
            KillMode = "control-group";

            # note: SBCL compiles code at runtime
            MemoryDenyWriteExecute = false;

            ReadWritePaths = [
              "${stateDir}/workspace"
              "${stateDir}/config"
              "${stateDir}/data"
              "${stateDir}/state"
              "${stateDir}/cache"
            ];
          };
        };

        systemd.services.autolith-tmux = {
          network-namespace = namespace;
          hardening = true;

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

          serviceConfig = {
            User = "autolith";
            Group = "autolith";
            UMask = "0077";
            WorkingDirectory = "${stateDir}/workspace";
            RuntimeDirectory = "autolith";
            RuntimeDirectoryMode = "0750";
            Type = "oneshot";
            RemainAfterExit = true;
            TimeoutStartSec = 120;
            ExecStartPre = tmuxPre;
            ExecStart = tmuxStart;
            ExecStop = tmuxStop;
            KillMode = "control-group";
            Environment = environment;

            # note: SBCL compiles code at runtime
            MemoryDenyWriteExecute = false;

            ReadWritePaths = [
              "${stateDir}/config"
              "${stateDir}/data"
              "${stateDir}/state"
              "${stateDir}/cache"
            ];
          };
        };
      };
    };
}
