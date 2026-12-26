{
  lib,
  self,
  pkgs,
  config,
  ...
}:
let
  inherit (lib.modules) mkIf;
  inherit (self.lib) mkSecret mkService;

  rdomain = config.networking.domain;

  cfg = config.garden.services.matrix;

  serverConfig."m.server" = "${config.services.matrix-synapse.settings.server_name}:443";
  clientConfig = {
    "m.homeserver".base_url = "https://${cfg.domain}";
  };

  mkWellKnown = data: ''
    types { }
    default_type application/json;
    add_header Access-Control-Allow-Origin *;
    add_header 'Referrer-Policy' 'origin-when-cross-origin';
    add_header X-Frame-Options DENY;
    add_header Content-Security-Policy "frame-ancestors 'none'" always;
    add_header X-Content-Type-Options nosniff;
    return 200 '${builtins.toJSON data}';
  '';
in
{
  imports = [
    (mkService "matrix" {
      port = 3012;
      host = "::1";
      domain = "matrix.${rdomain}";
    })
  ];

  config = mkIf cfg.enable {
    sops.secrets = {
      matrix = mkSecret {
        file = "matrix";
        owner = "matrix-synapse";
      };

      matrix-oidc-secret = mkSecret {
        file = "kanidm";
        key = "oauth2-matrix";
        owner = "matrix-synapse";
      };
    };

    services = {
      matrix-synapse = {
        enable = true;

        extraConfigFiles = [ config.sops.secrets.matrix.path ];
        settings = {
          withJemalloc = true;
          enable_registration = false;

          bcrypt_rounds = 14;

          password_config.enabled = false;
          oidc_providers = lib.lists.singleton {
            idp_id = "kanidm";
            idp_name = "Isabel's SSO";
            issuer = "https://${config.garden.services.kanidm.domain}/oauth2/openid/matrix";
            client_id = "matrix";
            client_secret_path = config.sops.secrets.matrix-oidc-secret.path;
            scopes = [
              "openid"
              "email"
              "profile"
            ];
            pkce_method = "always";
            user_mapping_provider.config = {
              localpart_template = "{{ user.preferred_username }}";
              display_name_template = "{{ user.name }}";
              email_template = "{{ user.email }}";
            };
          };

          # Don't report usage statistics, i really don't care
          report_stats = false;

          # domain for the server
          server_name = rdomain;
          public_baseurl = "https://${rdomain}";

          # media
          media_retention.remote_media_lifetime = "30d";
          max_upload_size = "100M";
          url_preview_enabled = true;
          url_preview_ip_range_blacklist = [
            "127.0.0.0/8"
            "10.0.0.0/8"
            "172.16.0.0/12"
            "192.168.0.0/16"
            "100.64.0.0/10"
            "192.0.0.0/24"
            "169.254.0.0/16"
            "192.88.99.0/24"
            "198.18.0.0/15"
            "192.0.2.0/24"
            "198.51.100.0/24"
            "203.0.113.0/24"
            "224.0.0.0/4"
            "::1/128"
            "fe80::/10"
            "fc00::/7"
            "2001:db8::/32"
            "ff00::/8"
            "fec0::/10"
          ];

          # db
          database = {
            name = "psycopg2";
            args = {
              host = "/run/postgresql";
              user = "matrix-synapse";
              database = "matrix-synapse";
              cp_min = 5;
              cp_max = 10;
            };
          };

          # listener configuration
          listeners = [
            {
              inherit (cfg) port;
              bind_addresses = [ cfg.host ];
              resources = [
                {
                  names = [
                    "client"
                    "federation"
                  ];
                  compress = true;
                }
              ];
              tls = false;
              type = "http";
              x_forwarded = true;
            }
          ];

          logConfig = ''
            version: 1

            # In systemd's journal, loglevel is implicitly stored, so let's omit it
            # from the message text.
            formatters:
                journal_fmt:
                    format: '%(name)s: [%(request)s] %(message)s'

            filters:
                context:
                    (): synapse.util.logcontext.LoggingContextFilter
                    request: ""

            handlers:
                journal:
                    class: systemd.journal.JournalHandler
                    formatter: journal_fmt
                    filters: [context]
                    SYSLOG_IDENTIFIER: synapse

            root:
                level: WARNING
                handlers: [journal]

            disable_existing_loggers: False
          '';
        };
      };

      postgresql = {
        initialScript = pkgs.writeText "synapse-init.sql" ''
          CREATE ROLE "matrix-synapse" WITH LOGIN PASSWORD 'synapse';
          CREATE DATABASE "matrix-synapse" WITH OWNER "matrix-synapse"
            TEMPLATE template0
            LC_COLLATE = "C"
            LC_CTYPE = "C";
        '';

        ensureDatabases = [ "matrix-sliding-sync" ];
        ensureUsers = lib.lists.singleton {
          name = "matrix-sliding-sync";
          ensureDBOwnership = true;
        };
      };

      nginx.virtualHosts.${rdomain} = {
        locations = {
          "= /.well-known/matrix/server".extraConfig = mkWellKnown serverConfig;
          "= /.well-known/matrix/client".extraConfig = mkWellKnown clientConfig;
          "/_matrix".proxyPass = "http://[${cfg.host}]:${toString cfg.port}";
          "/_synapse/client".proxyPass = "http://[${cfg.host}]:${toString cfg.port}";
        };
        serverAliases = [ "${cfg.domain}" ];
      };
    };
  };
}
