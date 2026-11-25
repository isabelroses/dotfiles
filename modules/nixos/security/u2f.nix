{ lib, config, ... }:
let
  inherit (lib.attrsets) mapAttrsToList;
  inherit (lib.lists) optionals;
  inherit (lib.modules) mkIf;
  inherit (lib.options) mkOption;
  inherit (lib.strings) concatStringsSep;
  inherit (lib.types) attrsOf listOf str;

  cfg = config.garden.system.security.u2f;

  mappings = concatStringsSep "\n" (
    mapAttrsToList (user: keys: "${user}:${concatStringsSep ":" keys}") cfg.keys
  );
in
{
  options.garden.system.security.u2f = {
    appId = mkOption {
      type = str;
      default = "pam://$HOSTNAME";
      description = ''
        The U2F application ID the keys were registered with. Change this only
        if you generated credentials with `pamu2fcfg -i`.
      '';
    };

    origin = mkOption {
      type = str;
      default = "pam://$HOSTNAME";
      description = ''
        The U2F origin the keys were registered with. A host-independent value
        lets the same keys work on every machine.
      '';
    };

    keys = mkOption {
      type = attrsOf (listOf str);
      default = { };
      example = {
        isabel = [
          "<keyHandle>,<userKey>,<caseType>,<options>"
        ];
      };
      description = ''
        Declarative U2F key mappings. Each string is one credential from
        `pamu2fcfg`; multiple keys for a user are colon-separated on disk.
        Leave this empty to keep using per-user `~/.config/Yubico/u2f_keys`.
      '';
    };
  };

  config = mkIf cfg.enable {
    warnings = optionals (!config.garden.device.capabilities.yubikey) [
      "U2F is enabled but garden.device.capabilities.yubikey is false."
    ];

    environment.etc = mkIf (cfg.keys != { }) {
      "u2f-mappings".text = "${mappings}\n";
    };

    security.pam.u2f.settings = {
      appid = cfg.appId;
      inherit (cfg) origin;
    }
    // (if cfg.keys == { } then { } else { authfile = "/etc/u2f-mappings"; });
  };
}
