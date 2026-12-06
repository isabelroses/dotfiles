{
  lib,
  pkgs,
  config,
  extpkgs,
  ...
}:
{
  programs.vicinae = {
    enable = config.garden.profiles.graphical.enable && pkgs.stdenv.hostPlatform.isLinux;
    systemd.enable = true;

    # keeps adding .mozilla and .librewolf
    enableFirefoxIntegration = false;
    enableLibrewolfIntegration = false;

    themes.oledppuccin = {
      meta = {
        version = 1;
        name = "Oledppuccin";
        description = "Oledppuccin";
        variant = "dark";
        inherits = "catppuccin-${config.catppuccin.flavor}";
      };

      colors.core = {
        background = "#000000";
        secondary_background = "#010101";
      };
    };

    settings = {
      window.opacity = 1;
      # corner radius comes from quickshell, which writes it to quickshell.json
      # to match its own rounding setting
      imports = [ "quickshell.json" ];
      telemetry.system_info = false;
      tray.enabled = false;
      compact_mode.enabled = true;

      theme = {
        dark.name = lib.mkForce "oledppuccin";
        light.name = lib.mkForce "oledppuccin";
      };
    };

    extensions = [
      extpkgs.vicinae-extensions-nix
      extpkgs.vicinae-extensions-pdsls
      extpkgs.vicinae-extensions-wifi-commander
      extpkgs.vicinae-extensions-bluetooth
    ];
  };
}
