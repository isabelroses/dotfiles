{
  lib,
  pkgs,
  self,
  config,
  osClass,
  ...
}:
let
  inherit (lib.modules) mkIf;
  cfg = config.garden.style;

  schema = pkgs.gsettings-desktop-schemas;

  squareWindowsCss = ''
    window, window.csd, window.solid-csd, window.background,
    window decoration, window.csd decoration, decoration,
    window > headerbar, window .titlebar, window headerbar {
      border-radius: 0;
    }
  '';

  # catppuccin-gtk only knows catppuccin, so build mocha and swap each of its
  # colours for the hermit one in the compiled css, as hex and as the
  # `r, g, b` sass writes inside rgba()
  p = self.lib.palette;
  hermitFor = {
    "#1e1e2e" = p.base; # base
    "#181825" = p.base; # mantle
    "#11111b" = p.base; # crust
    "#313244" = p.overlay; # surface0
    "#45475a" = p.border; # surface1
    "#585b70" = p.borderStrong; # surface2
    "#6c7086" = p.textSubtle; # overlay0
    "#7f849c" = p.textMuted; # overlay1
    "#9399b2" = p.textMuted; # overlay2
    "#a6adc8" = p.textMuted; # subtext0
    "#bac2de" = p.text; # subtext1
    "#cdd6f4" = p.text; # text
    "#f5c2e7" = p.accent; # pink, the accent it was built with
    "#f38ba8" = p.alert; # red
    "#eff1f5" = p.text; # colloid's dark variant writes text in latte base
  };
  # colloid's black backgrounds; hex only, so rgba(0, 0, 0, …) shadows stay
  hermitForHex = {
    "#000000" = p.base;
    "#010101" = p.surface;
  };
  channels =
    hex:
    lib.strings.concatMapStringsSep ", "
      (i: toString (lib.trivial.fromHexString (builtins.substring i 2 hex)))
      [
        1
        3
        5
      ];
  recolour =
    lib.strings.concatStrings (
      lib.attrsets.mapAttrsToList (from: to: ''
        -e 's/${from}\b/${to}/gI' -e 's/(${channels from},/(${channels to},/g' \
      '') hermitFor
    )
    + lib.strings.concatStrings (
      lib.attrsets.mapAttrsToList (from: to: ''
        -e 's/${from}\b/${to}/gI' \
      '') hermitForHex
    );
in
{
  config = mkIf (config.garden.profiles.graphical.enable && osClass == "nixos") {
    xdg = {
      systemDirs.data = [ "${schema}/share/gsettings-schemas/${schema.name}" ];

      configFile =
        let
          gtk4Dir = "${config.gtk.theme.package}/share/themes/${config.gtk.theme.name}/gtk-4.0";
        in
        {
          "gtk-4.0/assets".source = "${gtk4Dir}/assets";
          "gtk-4.0/gtk.css".source = "${gtk4Dir}/gtk.css";
          "gtk-4.0/gtk-dark.css".source = "${gtk4Dir}/gtk-dark.css";
        };
    };

    # gtk4 on wayland takes the decoration layout from the settings portal,
    # which reads this, rather than gtk-decoration-layout in settings.ini
    dconf.settings."org/gnome/desktop/wm/preferences".button-layout = "appmenu:";

    home = {
      packages = [
        pkgs.glib # gsettings
      ];

      # gtk applications should use xdg specified settings
      sessionVariables.GTK_USE_PORTAL = "1";
    };

    gtk = {
      enable = true;

      theme = {
        # mocha pink is what hermitFor maps from, whatever catppuccin is set to
        name = "catppuccin-mocha-pink-standard";
        package =
          (pkgs.catppuccin-gtk.override {
            size = "standard";
            accents = [ "pink" ];
            variant = "mocha";
          }).overrideAttrs
            (oa: {
              nativeBuildInputs = oa.nativeBuildInputs or [ ] ++ [
                config.catppuccin.sources.whiskers
              ];

              preInstall = ''
                cd sources/patches/colloid
                whiskers palette.tera
                cd -
              '';

              # recolour to hermit and square off windows, for gtk3 and gtk4
              postInstall = oa.postInstall or "" + ''
                for css in $out/share/themes/*/gtk-{3,4}.0/gtk{,-dark}.css; do
                  sed -i ${recolour} "$css"
                  echo ${lib.strings.escapeShellArg squareWindowsCss} >> "$css"
                done
              '';
            });
      };

      font = {
        # ui type is hermit's mono; berkeley stays in the terminal
        name = "IBM Plex Mono";
        inherit (cfg.fonts) size;
      };

      colorScheme = "dark";

      gtk3.extraConfig = {
        gtk-decoration-layout = "appmenu:none";

        gtk-xft-antialias = 1;
        gtk-xft-hinting = 1;
        gtk-xft-hintstyle = "hintslight";

        # stop annoying sounds
        gtk-enable-event-sounds = 0;
        gtk-enable-input-feedback-sounds = 0;
        gtk-error-bell = 0;

        # config that is not the same as gtk4
        gtk-toolbar-style = "GTK_TOOLBAR_BOTH";
        gtk-toolbar-icon-size = "GTK_ICON_SIZE_LARGE_TOOLBAR";

        gtk-button-images = 1;
        gtk-menu-images = 1;
      };

      gtk4 = {
        inherit (config.gtk) theme;

        extraConfig = {
          gtk-decoration-layout = "appmenu:none";

          gtk-xft-antialias = 1;
          gtk-xft-hinting = 1;
          gtk-xft-hintstyle = "hintslight";

          # stop annoying sounds again
          gtk-enable-event-sounds = 0;
          gtk-enable-input-feedback-sounds = 0;
          gtk-error-bell = 0;
        };
      };
    };
  };
}
