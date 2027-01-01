# might need this later
# https://discourse.nixos.org/t/reuse-lets-encrypt-acme-certificate-for-multiple-services-with-lego/6720
# https://ashhhleyyy.dev/blog/2023-02-05-from-keycloak-to-kanidm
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
  certs = config.security.acme.certs.${rdomain};
  certDir = certs.directory;

  cfg = config.garden.services.kanidm;
  cfg' = config.garden.services;
in
{
  imports = [
    (mkService "kanidm" {
      port = 3010;
      domain = "sso.${rdomain}";
      ldapPort = 3636;
    })
  ];

  config = mkIf cfg.enable {
    sops.secrets = {
      kanidm-admin-password = mkSecret {
        file = "kanidm";
        key = "admin-password";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-idm-admin-password = mkSecret {
        file = "kanidm";
        key = "idm-admin-password";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-forgejo = mkSecret {
        file = "kanidm";
        key = "oauth2-forgejo";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-linkwarden = mkSecret {
        file = "kanidm";
        key = "oauth2-linkwarden";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-wakapi = mkSecret {
        file = "kanidm";
        key = "oauth2-wakapi";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-immich = mkSecret {
        file = "kanidm";
        key = "oauth2-immich";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-vaultwarden = mkSecret {
        file = "kanidm";
        key = "oauth2-vaultwarden";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-matrix = mkSecret {
        file = "kanidm";
        key = "oauth2-matrix";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-jellyfin = mkSecret {
        file = "kanidm";
        key = "oauth2-jellyfin";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-grafana = mkSecret {
        file = "kanidm";
        key = "oauth2-grafana";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
      kanidm-oauth2-scry = mkSecret {
        file = "kanidm";
        key = "oauth2-scry";
        owner = "kanidm";
        group = "kanidm";
        mode = "440";
      };
    };

    services = {
      kanidm = {
        # we need to change the package so we have patches that allow us to provision secrets
        package = pkgs.kanidmWithSecretProvisioning_1_12;

        server = {
          enable = true;

          settings = {
            version = "2";
            inherit (cfg) domain;
            origin = "https://${cfg.domain}";
            bindaddress = "${cfg.host}:${toString cfg.port}";
            ldapbindaddress = "${cfg.host}:${toString cfg.ldapPort}";
            tls_chain = "${certDir}/fullchain.pem";
            tls_key = "${certDir}/key.pem";
          };
        };

        provision = {
          enable = true;

          adminPasswordFile = config.sops.secrets.kanidm-admin-password.path;
          idmAdminPasswordFile = config.sops.secrets.kanidm-idm-admin-password.path;

          persons.isabel = {
            displayName = "isabel";
            legalName = "isabel";
            mailAddresses = [ "isabel@${rdomain}" ];
            groups = [
              "forgejo.access"
              "forgejo.admins"
              "linkwarden.access"
              "wakapi.access"
              "immich.access"
              "immich.admins"
              "vaultwarden.access"
              "matrix.access"
              "jellyfin.access"
              "jellyfin.admins"
              "grafana.access"
              "grafana.admins"
              "scry.access"
            ];
          };

          groups = {
            "forgejo.access" = { };
            "forgejo.admins" = { };

            "linkwarden.access" = { };

            "wakapi.access" = { };

            "immich.access" = { };
            "immich.admins" = { };

            "vaultwarden.access" = { };

            "matrix.access" = { };

            "jellyfin.access" = { };
            "jellyfin.admins" = { };

            "grafana.access" = { };
            "grafana.admins" = { };

            "scry.access" = { };
          };

          systems.oauth2 = {
            forgejo = {
              displayName = "Forgejo";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/forgejo.svg";
                hash = "sha256-rFqblD/6KwswWk6iHdi3VkyKjswI0uPWEnT35hlz56U=";
              };
              originUrl = "https://${cfg'.forgejo.domain}/user/oauth2/Isabel%27s%20SSO/callback";
              originLanding = "https://${cfg'.forgejo.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-forgejo.path;
              scopeMaps."forgejo.access" = [
                "openid"
                "email"
                "profile"
              ];
              # WARNING: PKCE is currently not supported by gitea/forgejo,
              # see https://github.com/go-gitea/gitea/issues/21376
              allowInsecureClientDisablePkce = true;
              preferShortUsername = true;
              claimMaps.groups = {
                joinType = "array";
                valuesByGroup."forgejo.admins" = [ "admin" ];
              };
            };

            linkwarden = {
              displayName = "linkwarden";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/webp/linkwarden.webp";
                hash = "sha256-5k6lJPtwhPx/1z/BJ8bv31p+Nsf8FEvuFa09RD8VEts=";
              };
              originUrl = "https://bookmark.isabelroses.com/api/v1/auth/callback/authentik";
              originLanding = "https://bookmark.isabelroses.com/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-linkwarden.path;
              preferShortUsername = true;
              enableLegacyCrypto = true;
              scopeMaps."linkwarden.access" = [
                "openid"
                "email"
                "profile"
              ];
            };

            wakapi = {
              displayName = "wakapi";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/wakapi.svg";
                hash = "sha256-QMAB0lrV/PaN3jERZPeB3Dequ8XWwq+qsMooEp/WlqY=";
              };
              originUrl = "https://${cfg'.wakapi.domain}/oidc/kanidm/callback";
              originLanding = "https://${cfg'.wakapi.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-wakapi.path;
              allowInsecureClientDisablePkce = true;
              preferShortUsername = true;
              scopeMaps."wakapi.access" = [
                "openid"
                "email"
                "profile"
              ];
            };

            immich = {
              displayName = "immich";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/immich.svg";
                hash = "sha256-pdSkOJnmP/x+lyRgNPf2PN/cQQqoA8VxPVRSkGAcTYk=";
              };
              originUrl = [
                "https://${cfg'.immich.domain}/auth/login"
                "https://${cfg'.immich.domain}/api/oauth/mobile-redirect"
              ];
              originLanding = "https://${cfg'.immich.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-immich.path;
              preferShortUsername = true;
              scopeMaps."immich.access" = [
                "openid"
                "email"
                "profile"
              ];
              claimMaps.immich_role = {
                joinType = "array";
                valuesByGroup = {
                  "immich.access" = [ "user" ];
                  "immich.admins" = [ "admin" ];
                };
              };
            };

            vaultwarden = {
              displayName = "Vaultwarden";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/vaultwarden.svg";
                hash = "sha256-r6OvcjtN5/UC0syWI1KEKly0ECa7WUCp+XDLUnG5Rys=";
              };
              originUrl = "https://${cfg'.vaultwarden.domain}/identity/connect/oidc-signin";
              originLanding = "https://${cfg'.vaultwarden.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-vaultwarden.path;
              preferShortUsername = true;
              scopeMaps."vaultwarden.access" = [
                "openid"
                "email"
                "profile"
              ];
            };

            matrix = {
              displayName = "Matrix";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/matrix.svg";
                hash = "sha256-riyL+sPIklJ0qrcyZHcuzH6gTF+k99CKIjuB8x1KJWM=";
              };
              originUrl = "${config.services.matrix-synapse.settings.public_baseurl}/_synapse/client/oidc/callback";
              originLanding = "https://${cfg'.matrix.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-matrix.path;
              preferShortUsername = true;
              scopeMaps."matrix.access" = [
                "openid"
                "email"
                "profile"
              ];
            };

            jellyfin = {
              displayName = "Jellyfin";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/jellyfin.svg";
                hash = "sha256-f1PPCD27MRnsjFrL2AScUDMidhfkYVQPcFkawQkSQwY=";
              };
              originUrl = [
                "https://${cfg'.jellyfin.domain}/sso/OID/start/kanidm"
                "https://${cfg'.jellyfin.domain}/sso/OID/redirect/kanidm"
              ];
              originLanding = "https://${cfg'.jellyfin.domain}/sso/OID/start/kanidm";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-jellyfin.path;
              preferShortUsername = true;
              scopeMaps."jellyfin.access" = [
                "openid"
                "email"
                "profile"
              ];
              claimMaps.jellyfin_role = {
                joinType = "array";
                valuesByGroup = {
                  "jellyfin.access" = [
                    "user"
                    "tvuser"
                  ];
                  "jellyfin.admins" = [
                    "admin"
                    "tvadmin"
                  ];
                };
              };
            };

            grafana = {
              displayName = "Grafana";
              imageFile = pkgs.fetchurl {
                url = "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@d4b500dc40a8e1043b1581cabb7208892cf35472/svg/grafana.svg";
                hash = "sha256-jzKJcHPuk1lKsjOUgu8hyjdnBEBV2oniuvkGbSVZLfc=";
              };
              originUrl = "https://${cfg'.grafana.domain}/login/generic_oauth";
              originLanding = "https://${cfg'.grafana.domain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-grafana.path;
              preferShortUsername = true;
              scopeMaps."grafana.access" = [
                "openid"
                "email"
                "profile"
              ];
              claimMaps.grafana_role = {
                joinType = "array";
                valuesByGroup."grafana.admins" = [ "Admin" ];
              };
            };

            # oauth2-proxy on amity
            scry = {
              displayName = "scry";
              originUrl = "https://scry.${rdomain}/oauth2/callback";
              originLanding = "https://scry.${rdomain}/";
              basicSecretFile = config.sops.secrets.kanidm-oauth2-scry.path;
              preferShortUsername = true;
              scopeMaps."scry.access" = [
                "openid"
                "email"
                "profile"
              ];
            };
          };
        };
      };

      nginx.virtualHosts.${cfg.domain} = {
        locations."/".proxyPass = "https://${config.services.kanidm.server.settings.bindaddress}";
      };
    };

    systemd.services.kanidm = {
      after = [ "acme-selfsigned-internal.${rdomain}.target" ];
      serviceConfig = {
        RestartSec = "60";
        SupplementaryGroups = [ certs.group ];
        BindReadOnlyPaths = [ certDir ];
      };
    };
  };
}
