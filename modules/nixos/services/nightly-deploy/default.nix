{
  lib,
  pkgs,
  self,
  config,
  ...
}:
let
  inherit (lib.modules) mkIf;
  inherit (lib.strings) concatMapStringsSep;
  inherit (self.lib) mkSecret mkService;

  inherit (config.sops) secrets;
  inherit (config.networking) hostName;
  cfg = config.garden.services.nightly-deploy;

  # name=address=mode, see nightly-deploy.sh
  hostEntry =
    name:
    let
      fleet = config.garden.fleet.${name};
    in
    if name == hostName then
      "${name}=-=self"
    else
      "${name}=${fleet.tailnetIp}=${if fleet.arch == "x86_64" then "local" else "remote"}";

  # lethe runs plain ssh, so NIX_SSHOPTS alone would miss it
  ssh = pkgs.writeShellScriptBin "ssh" ''
    exec ${lib.getExe pkgs.openssh} -F "$STATE_DIRECTORY/ssh_config" "$@"
  '';

  nightly-deploy = pkgs.writeShellApplication {
    name = "nightly-deploy";
    runtimeInputs = [
      ssh
      pkgs.coreutils
      pkgs.curl
      pkgs.gh
      pkgs.gnugrep
      pkgs.jq
      pkgs.openssh
      config.nix.package
      config.system.build.nixos-rebuild
      config.systemd.package
      config.services.lethe-server.package
    ];
    text = builtins.readFile ./nightly-deploy.sh;
  };
in
{
  imports = [
    (mkService "nightly-deploy" {
      # deployed in this order; this host should be last
      hosts = [
        "minerva"
        "isis"
        "skadi"
        "freyja"
      ];
    })
  ];

  config = mkIf cfg.enable {
    sops.secrets = {
      nightly-deploy-ssh-key = mkSecret {
        file = "deploy";
        key = "ssh-key";
      };
      nightly-deploy-ha-token = mkSecret {
        file = "deploy";
        key = "ha-token";
      };
      nightly-deploy-gh-token = mkSecret {
        file = "deploy";
        key = "gh-token";
      };
    };

    environment.systemPackages = [ nightly-deploy ];

    systemd = {
      services = {
        nightly-deploy = {
          description = "Deploy the fleet from a CI-green main";
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];

          # it switches this host too, so its own switch must not kill it
          restartIfChanged = false;
          stopIfChanged = false;

          environment = {
            REPO = "isabelroses/dotfiles";
            HOSTS = concatMapStringsSep " " hostEntry cfg.hosts;
            SSH_KEY = secrets.nightly-deploy-ssh-key.path;
            GH_TOKEN_FILE = secrets.nightly-deploy-gh-token.path;
            GH_CONFIG_DIR = "/var/lib/nightly-deploy/gh";
            HA_URL = "http://127.0.0.1:${toString config.garden.services.home-assistant.port}";
            HA_NOTIFY = "mobile_app_pixel_7a";
            HA_TOKEN_FILE = secrets.nightly-deploy-ha-token.path;
            LETHE_SERVER = "http://127.0.0.1:${toString config.garden.services.lethe.port}";
            LETHE_TOKEN_FILE = secrets.lethe-token.path;
          };

          serviceConfig = {
            Type = "oneshot";
            # a wedged run must not block every later night
            TimeoutStartSec = "3h";
            ExecStart = lib.getExe nightly-deploy;
            StateDirectory = "nightly-deploy";
          };
        };

        update-flake-dispatch = {
          description = "Dispatch the flake.lock update workflow";
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          environment.GH_CONFIG_DIR = "/tmp/gh";
          script = ''
            GH_TOKEN=$(< "$CREDENTIALS_DIRECTORY/gh-token") \
              ${lib.getExe pkgs.gh} workflow run update.yml --repo isabelroses/dotfiles --ref main
          '';
          serviceConfig = {
            Type = "oneshot";
            DynamicUser = true;
            LoadCredential = "gh-token:${secrets.nightly-deploy-gh-token.path}";
          };
        };
      };

      timers = {
        nightly-deploy = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "*-*-* 02:00:00 UTC";
            Persistent = false;
          };
        };

        update-flake-dispatch = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "*-*-* 00:45:00 UTC";
            Persistent = true;
          };
        };
      };
    };
  };
}
