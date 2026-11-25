{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib.lists) optionals;
  inherit (lib.modules) mkForce mkIf;
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib.types) bool;

  cfg = config.garden.system.security.ssh.tpmHostKeys;
in
{
  options.garden.system.security.ssh.tpmHostKeys = {
    enable = mkEnableOption ''
      TPM-sealed SSH host keys

      This adds a TPM-backed ECDSA host key alongside the normal file-backed
      keys. The agent runs as a system service and sshd reads the key through
      HostKeyAgent.
    '';

    fallbackHostKeys = mkOption {
      type = bool;
      default = true;
      description = ''
        Keep the normal file-backed host keys as well. Disabling this removes
        every file-backed key and makes SSH depend entirely on the TPM working.
      '';
    };
  };

  config = mkIf cfg.enable {
    warnings =
      optionals (!config.garden.device.capabilities.tpm) [
        "TPM host keys are enabled but garden.device.capabilities.tpm is false."
      ]
      ++ optionals (!cfg.fallbackHostKeys) [
        "SSH no longer has file-backed host keys; a broken TPM will prevent SSH logins."
      ];

    environment.systemPackages = [ pkgs.ssh-tpm-agent ];

    systemd.sockets."ssh-tpm-agent" = {
      description = "SSH TPM agent socket";

      socketConfig = {
        ListenStream = "/run/ssh-tpm-agent.sock";
        SocketMode = "0600";
        Service = "ssh-tpm-agent.service";
      };

      wantedBy = [ "sockets.target" ];
    };

    systemd.services."ssh-tpm-genkeys" = {
      description = "Generate TPM-sealed SSH host keys";

      unitConfig.ConditionPathExists = [
        "|!/etc/ssh/ssh_tpm_host_ecdsa_key"
        "|!/etc/ssh/ssh_tpm_host_ecdsa_key.pub"
      ];

      serviceConfig = {
        ExecStart = "${pkgs.ssh-tpm-agent}/bin/ssh-tpm-keygen -A";
        Type = "oneshot";
        RemainAfterExit = true;
      };

      wantedBy = [ "multi-user.target" ];
    };

    systemd.services."ssh-tpm-agent" = {
      description = "SSH TPM agent";

      unitConfig = {
        Wants = [ "ssh-tpm-genkeys.service" ];
        After = [
          "ssh-tpm-genkeys.service"
          "network.target"
        ];
        Requires = [ "ssh-tpm-agent.socket" ];
      };

      serviceConfig = {
        ExecStart = "${pkgs.ssh-tpm-agent}/bin/ssh-tpm-agent --key-dir /etc/ssh";
        KillMode = "process";
        Restart = "always";
      };

      wantedBy = [ "multi-user.target" ];
    };

    services.openssh.extraConfig = lib.mkAfter ''
      HostKeyAgent /run/ssh-tpm-agent.sock
      HostKey /etc/ssh/ssh_tpm_host_ecdsa_key
    '';

    services.openssh.hostKeys = mkIf (!cfg.fallbackHostKeys) (mkForce [ ]);
  };
}
