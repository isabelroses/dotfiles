{
  lib,
  self,
  pkgs,
  self',
  config,
  ...
}:
let
  inherit (self.lib) mkService;
  inherit (lib.modules) mkIf;

  cfg = config.garden.services.home-assistant;
  hassDir = config.services.home-assistant.configDir;
  thread = cfg.radio != null;
in
{
  imports = [
    (mkService "home-assistant" {
      port = 8123;
      host = "0.0.0.0";
      domain = "home.${config.networking.domain}";
      # serial path of a thread rcp radio, setting it enables the openthread border router
      radio = null;
    })
  ];

  config = mkIf cfg.enable {
    networking.firewall = {
      allowedTCPPorts = [ cfg.port ];
      allowedUDPPorts = [
        # matter finds devices through mdns, and multicast replies never
        # match a conntrack entry so they get dropped without this
        5353
        # matter's operational port, devices send subscription reports here
        # long after any conntrack entry has expired
        5540
      ];
      interfaces.wpan0.allowedUDPPortRanges = mkIf thread [
        {
          from = 32768;
          to = 60999;
        }
      ];
    };

    services = {
      home-assistant = {
        enable = true;

        # there is no add-on store on nixos, so anything extra is either a
        # component here or its own nixos service below
        extraComponents = [
          "default_config"
          "isal"

          # onboarding sets these up, and they fail without their deps
          "analytics"
          "google_translate"
          "met"
          "radio_browser"
          "shopping_list"

          # matter and thread for the ikea devices
          "matter"
          "otbr"
          "thread"

          # watching the server and closet
          "systemmonitor"
          "wake_on_lan"

          # misc
          "pi_hole"
          "gatus"

          "prometheus"
        ];

        # the recorder needs a driver to talk to postgres
        extraPackages = ps: [ ps.psycopg2 ];

        customComponents = [
          (config.services.home-assistant.package.python3Packages.callPackage ./cudy-router.nix { })
        ];

        customLovelaceModules = [
          pkgs.home-assistant-custom-lovelace-modules.mushroom
          pkgs.home-assistant-custom-lovelace-modules.mini-graph-card
          self'.legacyPackages.mushroom-strategy
        ];

        config = {
          default_config = { };

          prometheus = { };

          # no host means the unix socket, where peer auth lets hass in
          recorder.db_url = "postgresql://@/hass";

          http = {
            server_host = [ cfg.host ];
            server_port = cfg.port;
          };

          frontend.themes.mushroom_custom =
            let
              p = self.lib.palette;
              rgb = name: lib.strings.replaceStrings [ " " ] [ ", " ] p.rgb.${name};
            in
            {
              modes.dark = { };

              # hermit: ink is the accent, red only for errors
              primary-color = p.accent;
              accent-color = p.accent;
              rgb-primary-color = rgb "accent";
              rgb-accent-color = rgb "accent";
              light-primary-color = p.text;
              dark-primary-color = p.textMuted;
              text-primary-color = p.textOnAccent;
              text-accent-color = p.textOnAccent;

              primary-text-color = p.text;
              secondary-text-color = p.textMuted;
              disabled-text-color = p.textSubtle;
              rgb-primary-text-color = rgb "text";

              primary-font-family = ''"IBM Plex Mono", ui-monospace, monospace'';
              paper-font-common-base_-_font-family = ''"IBM Plex Mono", ui-monospace, monospace'';
              ha-card-border-radius = "0";
              ha-dialog-border-radius = "0";
              mush-chip-border-radius = "0";
              mush-icon-border-radius = "0";
              mush-control-border-radius = "0";
              mush-badge-border-radius = "0";

              primary-background-color = p.base;
              secondary-background-color = p.base;
              lovelace-background = p.base;
              card-background-color = p.base;
              ha-card-background = p.base;
              # popups and menus need a step up or they vanish into the page
              ha-dialog-surface-background = p.surface;
              mdc-theme-surface = p.surface;

              app-header-background-color = p.base;
              app-header-text-color = p.text;
              sidebar-background-color = p.base;
              sidebar-text-color = p.textMuted;
              sidebar-icon-color = p.textMuted;
              sidebar-selected-text-color = p.text;
              sidebar-selected-icon-color = p.text;

              border-color = p.border;
              divider-color = p.border;
              outline-color = p.borderStrong;

              state-icon-color = p.textMuted;
              state-active-color = p.text;
              state-on-color = p.text;
              state-off-color = p.textSubtle;
              state-unavailable-color = p.borderStrong;

              error-color = p.alert;
              warning-color = p.textMuted;
              success-color = p.text;
              info-color = p.textMuted;

              switch-checked-color = p.text;
              switch-checked-button-color = p.text;
              switch-checked-track-color = p.textMuted;
              switch-unchecked-button-color = p.textSubtle;
              switch-unchecked-track-color = p.border;
              paper-slider-knob-color = p.text;
              paper-slider-active-color = p.text;
              paper-slider-container-color = p.border;

              # mushroom tints entities by kind; with no hue they all read as ink
              mush-rgb-state-light = rgb "text";
              mush-rgb-red = rgb "alert";
              mush-rgb-pink = rgb "text";
              mush-rgb-purple = rgb "text";
              mush-rgb-blue = rgb "text";
              mush-rgb-light-blue = rgb "text";
              mush-rgb-cyan = rgb "text";
              mush-rgb-teal = rgb "text";
              mush-rgb-green = rgb "text";
              mush-rgb-yellow = rgb "text";
              mush-rgb-orange = rgb "text";
              mush-rgb-grey = rgb "textSubtle";
              mush-rgb-disabled = rgb "borderStrong";

              mush-title-padding = "12px 12px 6px";
              ha-card-box-shadow = "inset 0px 0px 0px 1px var(--border-color)";
              ha-card-border-color = "rgba(0,0,0,0)";
            };

          # gatus fires this event when an endpoint goes down or comes back
          "automation nix" = lib.lists.singleton {
            alias = "Gatus alert to phone";
            triggers = lib.lists.singleton {
              trigger = "event";
              event_type = "gatus_alert";
            };
            actions = lib.lists.singleton {
              action = "notify.mobile_app_pixel_7a";
              data = {
                title = "{{ trigger.event.data.endpoint }}";
                message = "{{ 'down' if trigger.event.data.status == 'triggered' else 'back up' }}";
              };
            };
          };

          # let things made in the ui live alongside the nix config
          "automation ui" = "!include automations.yaml";
          "scene ui" = "!include scenes.yaml";
          "script ui" = "!include scripts.yaml";
        };
      };

      postgresql = {
        ensureDatabases = [ "hass" ];
        ensureUsers = lib.lists.singleton {
          name = "hass";
          ensureDBOwnership = true;
        };
      };

      matterjs-server = {
        enable = true;
        extraArgs = [
          "--enable-time-sync"
          # our devices are paired to a fabric created by python-matter-server,
          # which uses vendor id 4939 (0x134B), not matter.js's default 0xFFF1.
          # if these don't match, the server ignores that fabric and starts a
          # new empty one, so every device disappears
          "--vendorid=4939"
        ];
      };

      openthread-border-router = mkIf thread {
        enable = true;
        radio = {
          device = cfg.radio;
          # the MG24's thread firmware (SL-OPENTHREAD 2.4.4.0) talks 115200,
          # and CTS is never raised so flow control would block every write
          baudRate = 115200;
          flowControl = false;
        };
      };
    };

    systemd.services.matterjs-server.environment.TZ = "Europe/London";

    systemd.tmpfiles.rules = map (f: "f ${hassDir}/${f} 0644 hass hass") [
      "automations.yaml"
      "scenes.yaml"
      "scripts.yaml"
    ];
  };
}
