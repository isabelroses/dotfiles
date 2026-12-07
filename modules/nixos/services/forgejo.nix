{
  lib,
  self,
  pkgs,
  config,
  options,
  ...
}:
let
  cfg = config.garden.services.forgejo;
  socket = "http://unix:${config.services.forgejo.settings.server.HTTP_ADDR}";
  rdomain = config.networking.domain;

  inherit (lib.modules)
    mkIf
    mkForce
    ;
  inherit (self.lib) mkSecret journalJail mkService;

  p = self.lib.palette;
in
{
  imports = [
    (mkService "forgejo" {
      port = 3011;
      domain = "git.${rdomain}";
    })
  ];

  config = mkIf cfg.enable {
    sops.secrets = {
      mailserver-git-nohash = mkSecret {
        file = "mailserver";
        key = "git-nohash";
        owner = "forgejo";
        group = "forgejo";
      };
    };

    garden.backups.jobs.forgejo.paths = [ config.services.forgejo.stateDir ];

    networking.firewall.allowedTCPPorts = [
      config.services.forgejo.settings.server.SSH_PORT
    ];

    catppuccin.sources.gitea = mkForce (
      pkgs.runCommandLocal "catppuccin-gitea-hermit" { } ''
        cp -r ${options.catppuccin.sources.default.gitea} $out
        chmod u+w $out
        cat > $out/theme-hermit.css <<'EOF'
        /* mocha keeps the syntax and diff colours, everything else is hermit */
        @import "./theme-catppuccin-mocha-pink.css";

        :root {
          --fonts-proportional: "IBM Plex Mono", ui-monospace, monospace;
          --fonts-monospace: "Berkeley Mono", "IBM Plex Mono", ui-monospace, monospace;
          --border-radius: 0;
          --border-radius-medium: 0;
          --border-radius-large: 0;
          --border-radius-full: 0;

          /* ink is the accent */
          --color-accent: ${p.accent};
          --color-primary: ${p.accent};
          --color-primary-contrast: ${p.textOnAccent};
          --color-primary-hover: color-mix(in srgb, ${p.accent} 85%, ${p.base});
          --color-primary-dark-1: color-mix(in srgb, ${p.accent} 90%, ${p.base});
          --color-primary-dark-2: color-mix(in srgb, ${p.accent} 80%, ${p.base});
          --color-primary-dark-3: color-mix(in srgb, ${p.accent} 70%, ${p.base});
          --color-primary-dark-4: color-mix(in srgb, ${p.accent} 60%, ${p.base});
          --color-primary-dark-5: color-mix(in srgb, ${p.accent} 50%, ${p.base});
          --color-primary-dark-6: color-mix(in srgb, ${p.accent} 40%, ${p.base});
          --color-primary-dark-7: color-mix(in srgb, ${p.accent} 30%, ${p.base});
          --color-primary-light-1: color-mix(in srgb, ${p.accent} 90%, white);
          --color-primary-light-2: color-mix(in srgb, ${p.accent} 80%, white);
          --color-primary-light-3: color-mix(in srgb, ${p.accent} 70%, white);
          --color-primary-light-4: color-mix(in srgb, ${p.accent} 60%, white);
          --color-primary-light-5: color-mix(in srgb, ${p.accent} 50%, white);
          --color-primary-light-6: color-mix(in srgb, ${p.accent} 40%, white);
          --color-primary-light-7: color-mix(in srgb, ${p.accent} 30%, white);
          --color-primary-alpha-10: color-mix(in srgb, ${p.accent} 10%, transparent);
          --color-primary-alpha-20: color-mix(in srgb, ${p.accent} 20%, transparent);
          --color-primary-alpha-30: color-mix(in srgb, ${p.accent} 30%, transparent);
          --color-primary-alpha-40: color-mix(in srgb, ${p.accent} 40%, transparent);
          --color-primary-alpha-50: color-mix(in srgb, ${p.accent} 50%, transparent);
          --color-primary-alpha-60: color-mix(in srgb, ${p.accent} 60%, transparent);
          --color-primary-alpha-70: color-mix(in srgb, ${p.accent} 70%, transparent);
          --color-primary-alpha-80: color-mix(in srgb, ${p.accent} 80%, transparent);
          --color-primary-alpha-90: color-mix(in srgb, ${p.accent} 90%, transparent);

          --color-text: ${p.text};
          --color-text-dark: ${p.text};
          --color-text-focus: ${p.text};
          --color-text-light: ${p.textMuted};
          --color-text-light-1: ${p.textMuted};
          --color-text-light-2: ${p.textSubtle};
          --color-text-light-3: ${p.textSubtle};
          --color-light-border: ${p.border};
          --color-input-border: ${p.border};
          --color-input-border-hover: ${p.borderStrong};
          --color-red: ${p.alert};

          --color-body: ${p.base};
          --color-navbar: ${p.base};
          --color-nav-bg: ${p.base};
          --color-header-wrapper: ${p.base};
          --color-footer: ${p.base};

          --color-box-body: ${p.surface};
          --color-box-header: ${p.surface};
          --color-code-bg: ${p.surface};

          --color-box-body-highlight: ${p.surfaceRaised};
          --color-button: ${p.surfaceRaised};
          --color-card: ${p.surfaceRaised};
          --color-input-background: ${p.surfaceRaised};
          --color-input-toggle-background: ${p.surfaceRaised};
          --color-menu: ${p.surfaceRaised};
          --color-secondary-bg: ${p.surfaceRaised};
          --color-markup-code-inline: ${p.surfaceRaised};
          --color-code-sidebar-bg: ${p.surfaceRaised};
          --color-tooltip-bg: ${p.surfaceRaised};

          --color-secondary: ${p.border};
          --color-timeline: ${p.border};
        }
        EOF
      ''
    );

    catppuccin.forgejo = {
      enable = true;
      flavor = "mocha";
      accent = "pink";
    };

    services = {
      fail2ban.jails.forgejo = journalJail "forgejo" [
        ''^.*Failed authentication attempt for .* from <ADDR>(?::\d+)?:''
        ''^.*router: completed \S+ \S+ for <ADDR>:\d+, 401 Unauthorized''
      ] { maxretry = 10; };

      forgejo = {
        enable = true;
        package = pkgs.forgejo;
        stateDir = "/srv/storage/forgejo/data";
        lfs.enable = true;

        secrets.mailer.PASSWD = config.sops.secrets.mailserver-git-nohash.path;

        settings = {
          federation.ENABLED = true;

          server = {
            PROTOCOL = "http+unix";
            ROOT_URL = "https://${cfg.domain}";
            HTTP_PORT = cfg.port;
            DOMAIN = cfg.domain;

            START_SSH_SERVER = false;
            # BUILTIN_SSH_SERVER_USER = "git";
            # LANDING_PAGE = "/explore/repos";

            SSH_CREATE_AUTHORIZED_KEYS_FILE = true;
            SSH_PORT = lib.lists.head config.services.openssh.ports;

            # fix gravatar images
            OFFLINE_MODE = false;
          };

          api.ENABLE_SWAGGER = false;

          # the fail2ban jail bans on the 401s in these
          log.LOGGER_ROUTER_MODE = ",";

          DEFAULT.APP_NAME = "iztea";
          attachment.ALLOWED_TYPES = "*/*";

          # the theme picker offers hermit and the stock ones; catppuccin's
          # other flavours stay on disk but off the list
          ui = {
            DEFAULT_THEME = mkForce "hermit";
            THEMES = mkForce "hermit,catppuccin-mocha-pink,forgejo-auto,forgejo-light,forgejo-dark";
          };

          "ui.meta" = {
            AUTHOR = "Isabel Roses";
            DESCRIPTION = "A super cool place to host git repos";
            KEYWORDS = "git,self-hosted,gitea,forgejo,isabelroses,catppuccin,open-source,nix,nixos";
          };

          actions = {
            ENABLED = false;
            DEFAULT_ACTIONS_URL = "https://code.forgejo.org";
          };

          database = {
            DB_TYPE = mkForce "postgres";
            HOST = "/run/postgresql";
            NAME = "forgejo";
            USER = "forgejo";
            PASSWD = "forgejo";
          };

          cache = {
            ENABLED = true;
            ADAPTER = "redis";
            HOST =
              let
                inherit (config.garden.services) redis;
              in
              "redis://:forgejo@${redis.host}:${toString redis.port}";
          };

          oauth2_client = {
            ACCOUNT_LINKING = "login";
            USERNAME = "nickname";
            ENABLE_AUTO_REGISTRATION = false;
            REGISTER_EMAIL_CONFIRM = false;
            UPDATE_AVATAR = true;
          };

          service = {
            DISABLE_REGISTRATION = true;
            ALLOW_ONLY_INTERNAL_REGISTRATION = true;
            EMAIL_DOMAIN_ALLOWLIST = "isabelroses.com";
            ALLOW_ONLY_EXTERNAL_REGISTRATION = false;
            ENABLE_INTERNAL_SIGNIN = false;
            ENABLE_BASIC_AUTHENTICATION = false;
          };

          session = {
            COOKIE_SECURE = true;
            # Sessions last for 1 week
            SESSION_LIFE_TIME = 86400 * 7;
          };

          other = {
            SHOW_FOOTER_VERSION = false;
            SHOW_FOOTER_TEMPLATE_LOAD_TIME = false;
            ENABLE_FEED = false;
          };

          migrations.ALLOWED_DOMAINS = "github.com, *.github.com, gitlab.com, *.gitlab.com";
          packages.ENABLED = false;

          repository = {
            PREFERRED_LICENSES = "MIT,GPL-3.0,GPL-2.0,LGPL-3.0,LGPL-2.1";
            # scrapers love hammering archive downloads (.bundle especially);
            # there is no per-format toggle, so zip/tar.gz go too
            DISABLE_DOWNLOAD_SOURCE_ARCHIVES = true;
          };

          "repository.upload" = {
            FILE_MAX_SIZE = 100;
            MAX_FILES = 10;
          };

          mailer = {
            ENABLED = true;
            PROTOCOL = "smtps";
            SMTP_ADDR = config.garden.services.mailserver.domain;
            USER = "git@${rdomain}";
          };
        };

        # backup
        dump.enable = false;
      };

      openssh.settings.UsePAM = mkForce true;

      postgresql = {
        ensureDatabases = [ "forgejo" ];
        ensureUsers = lib.lists.singleton {
          name = "forgejo";
          ensureDBOwnership = true;
        };
      };

      nginx = {
        appendHttpConfig = ''
          limit_req_zone $binary_remote_addr zone=forgejo_heavy:10m rate=30r/m;
        '';

        virtualHosts.${cfg.domain}.locations = {
          "/".proxyPass = socket;

          # crawlers walk these endlessly and each one is expensive to render
          "~ ^/[^/]+/[^/]+/(blame|commits|compare|raw)/" = {
            proxyPass = socket;
            extraConfig = ''
              limit_req zone=forgejo_heavy burst=20 nodelay;
              limit_req_status 429;
            '';
          };
        };
      };
    };
  };
}
