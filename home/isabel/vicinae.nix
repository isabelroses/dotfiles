{
  lib,
  pkgs,
  self,
  config,
  extpkgs,
  ...
}:
let
  p = self.lib.palette;
in
{
  programs.vicinae = {
    enable = config.garden.profiles.graphical.enable && pkgs.stdenv.hostPlatform.isLinux;
    systemd.enable = true;

    # keeps adding .mozilla and .librewolf
    enableFirefoxIntegration = false;
    enableLibrewolfIntegration = false;

    # hermit: bone on near black, ink as the accent
    themes.hermit = {
      meta = {
        version = 1;
        name = "Hermit";
        description = "Hermit";
        variant = "dark";
        inherits = "catppuccin-mocha";
      };

      colors = {
        core = {
          background = p.base;
          foreground = p.text;
          secondary_background = p.surface;
          inherit (p) border;
          inherit (p) accent;
        };

        list.item.selection = {
          background = p.overlay;
          secondary_background = p.surfaceRaised;
        };

        grid.item.background = p.surfaceRaised;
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
        dark.name = lib.mkForce "hermit";
        light.name = lib.mkForce "hermit";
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
