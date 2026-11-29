{
  lib,
  self,
  pkgs,
  inputs,
  config,
  ...
}:
let
  inherit (lib.modules)
    mkIf
    mkForce
    ;
  inherit (self.lib) mkSecret mkService;

  rdomain = config.networking.domain;
  cfg = config.garden.services.mailserver;

  autoconfigXml = pkgs.formats.xml { };

  autoconfigConfig = autoconfigXml.generate "config-v1.1.xml" {
    clientConfig = {
      "@version" = "1.1";
      emailProvider = {
        "@id" = rdomain;
        domain = rdomain;
        displayName = "isabelroses.com Mail";
        displayShortName = "isabelroses";
        incomingServer = {
          "@type" = "imap";
          hostname = config.mailserver.fqdn;
          port = "993";
          socketType = "SSL";
          authentication = "passwordCleartext";
          username = "%EMAILADDRESS%";
        };
        outgoingServer = {
          "@type" = "smtp";
          hostname = config.mailserver.fqdn;
          port = "465";
          socketType = "SSL";
          authentication = "passwordCleartext";
          username = "%EMAILADDRESS%";
        };
      };
    };
  };

in
{
  imports = [
    inputs.simple-nixos-mailserver.nixosModules.default
    (mkService "mailserver" { domain = "mail.${rdomain}"; })
  ];

  config = lib.modules.mkMerge [
    {
      # for some reason without doing it like this we get an eval error saying
      # that "null cannot be coerced to a string". which i assume is caused by
      # how lix handles pointers compared to nix
      mailserver.quota.enable = false;
    }

    (mkIf cfg.enable {
      sops.secrets = {
        mailserver-isabel = mkSecret {
          file = "mailserver";
          key = "isabel";
        };
        mailserver-jobs = mkSecret {
          file = "mailserver";
          key = "jobs";
        };
        mailserver-vaultwarden = mkSecret {
          file = "mailserver";
          key = "vaultwarden";
        };
        mailserver-database = mkSecret {
          file = "mailserver";
          key = "database";
        };
        mailserver-grafana = mkSecret {
          file = "mailserver";
          key = "grafana";
        };
        mailserver-git = mkSecret {
          file = "mailserver";
          key = "git";
        };
        mailserver-noreply = mkSecret {
          file = "mailserver";
          key = "noreply";
        };
        mailserver-spam = mkSecret {
          file = "mailserver";
          key = "spam";
        };
      };

      # required for roundcube
      networking.firewall.allowedTCPPorts = [
        80
        443
      ];

      # spamhaus refuses dnsbl lookups via public resolvers
      garden.system.networking.unbound.enable = true;

      mailserver = {
        enable = true;
        openFirewall = true;

        stateVersion = 5;

        storage = {
          directoryLayout = "fs";
          owner = "vmail";
          group = "vmail";
          path = "/srv/storage/mail/vmail";
        };

        listeners = {
          # Enable STARTTLS
          imap.enable = true;
          imaps.enable = true;

          # eww
          pop3.enable = false;
          pop3s.enable = false;

          submission.enable = false;
          submissions.enable = true;

          # Enable ManageSieve so that we don't need to change the config to update sieves
          manageSieve.enable = true;
        };

        # DKIM Settings
        dkim = {
          defaults.keyLength = 4096;
          keyDirectory = "/srv/storage/mail/dkim";
        };

        hierarchySeparator = "/";
        fqdn = cfg.domain;
        x509.useACMEHost = cfg.domain;
        domains = [ rdomain ];

        # Set all no-reply addresses
        rejectRecipients = [ "noreply@${rdomain}" ];

        accounts = {
          "isabel@${rdomain}" = {
            hashedPasswordFile = config.sops.secrets.mailserver-isabel.path;
            aliases = [
              "isabel"
              "isabelroses"
              "isabelroses@${rdomain}"
              "bell"
              "bell@${rdomain}"
              "me@${rdomain}"
              "admin"
              "admin@${rdomain}"
              "root"
              "root@${rdomain}"
              "postmaster"
              "postmaster@${rdomain}"
            ];
          };

          "jobs@${rdomain}" = {
            hashedPasswordFile = config.sops.secrets.mailserver-jobs.path;
            aliases = [
              "jobs"
              "jobs@${rdomain}"
              "job"
              "job@${rdomain}"
            ];
          };

          "git@${rdomain}" = {
            aliases = [
              "git"
              "git@${rdomain}"
            ];
            hashedPasswordFile = config.sops.secrets.mailserver-git.path;
          };

          "vaultwarden@${rdomain}" = {
            aliases = [
              "vaultwarden"
              "bitwarden"
              "bitwarden@${rdomain}"
            ];
            hashedPasswordFile = config.sops.secrets.mailserver-vaultwarden.path;
          };

          "grafana@${rdomain}" = {
            aliases = [
              "grafana"
              "monitor"
              "monitor@${rdomain}"
            ];
            hashedPasswordFile = config.sops.secrets.mailserver-grafana.path;
          };

          "noreply@${rdomain}" = {
            aliases = [ "noreply" ];
            hashedPasswordFile = config.sops.secrets.mailserver-noreply.path;
          };

          "spam@${rdomain}" = {
            aliases = [
              "spam"
              "shush"
              "shush@${rdomain}"
              "stfu"
              "stfu@${rdomain}"
              "bot"
              "bot@${rdomain}"
            ];
            hashedPasswordFile = config.sops.secrets.mailserver-spam.path;
          };
        };

        mailboxes = {
          Archive = {
            auto = "subscribe";
            special_use = "\\Archive";
          };
          Drafts = {
            auto = "subscribe";
            special_use = "\\Drafts";
          };
          Sent = {
            auto = "subscribe";
            special_use = "\\Sent";
          };
          Junk = {
            auto = "subscribe";
            special_use = "\\Junk";
          };
          Trash = {
            auto = "subscribe";
            special_use = "\\Trash";
          };
        };

        fullTextSearch = {
          enable = true;
          # index new email as they arrive
          autoIndex = true;
          fallback = false;
        };
      };

      services = {
        fail2ban.jails = {
          postfix.settings = {
            mode = "aggressive";
            port = "smtp,465,submission";
          };

          dovecot.settings = {
            mode = "aggressive";
            port = "pop3,pop3s,imap,imaps,submission,465,sieve";
          };
        };

        roundcube = {
          enable = true;

          package = pkgs.roundcube.withPlugins (
            plugins: builtins.attrValues { inherit (plugins) persistent_login carddav; }
          );

          # database = {
          #   host = "/run/postgresql";
          #   password = "";
          # };

          maxAttachmentSize = config.mailserver.messageSizeLimit / 1024 / 1024;

          dicts = [ pkgs.aspellDicts.en ];

          plugins = [
            "carddav"
            "managesieve"
            "persistent_login"
          ];

          # this is the url of the vhost, not necessarily the same as the fqdn of the mailserver
          hostName = "webmail.${rdomain}";
          extraConfig = ''
            $config['imap_host'] = array(
              'ssl://${config.mailserver.fqdn}' => "Isabel's Mail Server",
              'ssl://imap.gmail.com:993' => 'Google Mail',
            );
            $config['username_domain'] = array(
              '${config.mailserver.fqdn}' => '${rdomain}',
              'imap.gmail.com' => 'gmail.com',
            );
            $config['x_frame_options'] = false;
            # starttls needed for authentication, so the fqdn required to match
            # the certificate
            $config['smtp_host'] = "ssl://${config.mailserver.fqdn}";
            $config['smtp_user'] = "%u";
            $config['smtp_pass'] = "%p";
            $config['managesieve_host'] = "ssl://${config.mailserver.fqdn}";
            $config['managesieve_port'] = 4190;
          '';
        };

        nginx.virtualHosts = {
          "${cfg.domain}" = {
            forceSSL = true;
            enableACME = true;
          };

          "webmail.${rdomain}" = {
            locations."/".extraConfig = mkForce "";
          };

          "mta-sts.${rdomain}" = {
            # Serve the MTA-STS policy as a static file. When the policy
            # changes (especially mode or mx), update the id in the DNS TXT
            # record at _mta-sts so sending MTAs refresh their cached policy.
            root = pkgs.writeTextDir ".well-known/mta-sts.txt" ''
              version: STSv1
              mode: enforce
              mx: ${config.mailserver.fqdn}
              max_age: 86400
            '';
          };

          # Thunderbird autoconfiguration.
          "autoconfig.${rdomain}" = {
            root = pkgs.linkFarm "autoconfig-mail" [
              {
                name = "mail/config-v1.1.xml";
                path = autoconfigConfig;
              }
              {
                name = ".well-known/autoconfig/mail/config-v1.1.xml";
                path = autoconfigConfig;
              }
            ];
          };
        };

        postgresql = {
          ensureDatabases = [ "roundcube" ];
          ensureUsers = lib.lists.singleton {
            name = "roundcube";
            ensureDBOwnership = true;
          };
        };
      };

      security.acme.certs.${cfg.domain} = {
        reloadServices = [
          "postfix.service"
          "dovecot.service"
        ];
      };
    })
  ];
}
