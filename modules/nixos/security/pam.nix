{ lib, config, ... }:
let
  inherit (lib.attrsets) genAttrs;
  inherit (lib.modules) mkIf mkMerge;
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib.types) enum;

  cfg = config.garden.system.security.u2f;

  graphicalServices = [
    "login"
    "greetd"
    "tuigreet"
  ];

  u2fServices = [
    "login"
    "greetd"
    "tuigreet"
    "run0"
    "sudo"
  ];

  mkService = {
    oo7.enable = true;
    gnupg = {
      enable = true;
      noAutostart = true;
      storeOnly = true;
    };
  };
in
{
  options.garden.system.security.u2f = {
    enable = mkEnableOption "U2F authentication with pam_u2f";

    control = mkOption {
      type = enum [
        "required"
        "requisite"
        "sufficient"
        "optional"
      ];
      default = "required";
      description = ''
        The pam control for pam_u2f. `required` makes the key a second factor;
        `sufficient` lets the key replace a password.
      '';
    };
  };

  config.security.pam = mkMerge [
    {
      # fix "too many files open" errors while writing a lot of data at once
      # was previously a huge issue when rebuilding
      loginLimits = [
        {
          domain = "@wheel";
          item = "nofile";
          type = "soft";
          value = "524288";
        }
        {
          domain = "@wheel";
          item = "nofile";
          type = "hard";
          value = "1048576";
        }
      ];

      # allow screen lockers to also unlock the screen
      # (quickshell)
      services.quickshell.text = "auth include login";
    }

    (mkIf config.garden.profiles.graphical.enable {
      services = genAttrs graphicalServices (_: mkService);
    })

    (mkIf cfg.enable {
      u2f = {
        enable = true;
        inherit (cfg) control;
        settings = {
          cue = true;
        };
      };

      services = genAttrs u2fServices (_: {
        u2f.enable = true;
      });
    })
  ];
}
