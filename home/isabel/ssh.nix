{ config, ... }:
let
  inherit (config.sops) secrets;
  inherit (config.home) homeDirectory;
  sshDir = "${homeDirectory}/.ssh";
in
{
  programs.ssh = {
    inherit (config.garden.profiles.workstation) enable;
    enableDefaultConfig = false;

    includes = [ secrets.rsync-sshconf.path ];

    settings = {
      "*" = {
        forwardAgent = false;
        addKeysToAgent = "no";
        compression = true;
        serverAliveInterval = 0;
        serverAliveCountMax = 3;
        hashKnownHosts = true;
        userKnownHostsFile = "~/.ssh/known_hosts";
        controlMaster = "no";
        controlPath = "~/.ssh/master-%r@%n:%p";
        controlPersist = "no";
      };

      # keep-sorted start block=yes newline_separated=yes
      "amaterasu".hostname = "192.168.10.2";

      "amity" = {
        hostname = "143.47.240.116";
        identityFile = secrets.keys-amity.path;
      };

      "aur.archlinux.org" = {
        user = "aur";
        hostname = "aur.archlinux.org";
        identityFile = secrets.keys-aur.path;
      };

      "codeberg.org" = {
        user = "git";
        hostname = "codeberg.org";
        identityFile = secrets.keys-codeberg.path;
      };

      "freyja".hostname = "192.168.10.3";

      "git.auxolotl.org" = {
        user = "forgejo";
        hostname = "git.auxolotl.org";
      };

      "git.isabelroses.com" = {
        user = "forgejo";
        hostname = "git.isabelroses.com";
        identityFile = secrets.keys-git-isabel.path;
      };

      "github.com" = {
        user = "git";
        hostname = "github.com";
        identityFile = secrets.keys-gh.path;
      };

      "gitlab.com" = {
        user = "git";
        hostname = "gitlab.com";
      };

      "isis".hostname = "83.136.254.93";

      "minerva".hostname = "91.107.198.173";

      "skadi".hostname = "141.147.73.185";

      "tangled.org" = {
        user = "git";
        hostname = "tangled.org";
        identityFile = secrets.keys-tangled.path;
      };

      "tatsumaki".hostname = "192.168.86.5";
      # keep-sorted end
    };
  };

  home.file = {
    ".ssh/id_ecdsa.pub".text = ''
      ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBKlMy+f3DQIlk4RFQ9qPz4zcoj/tNyZz3Xwqw0r7INz+P5TtkUL7RuO2H1f959MKgsDvWLiPqYSC1r+C51nVHfAOlIeJsPH6tjZVVhLz7533BqyCFXkdpqv28a30lV04Qw==
    '';

    ".ssh/id_ed25519.pub".text = ''
      ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMQDiHbMSinj8twL9cTgPOfI6OMexrTZyHX27T8gnMj2
    '';
  };

  sops.secrets = {
    # keep-sorted start block=yes
    keys-amity = { };
    keys-aur = { };
    keys-codeberg = { };
    keys-gh = { };
    keys-git-isabel = { };
    keys-rsync.path = sshDir + "/rsync";
    keys-tangled = { };
    rsync-sshconf = { };
    # keep-sorted end
  };
}
