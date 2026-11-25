# https://github.com/NixOS/nixpkgs/blob/master/nixos/modules/profiles/hardened.nix
# https://github.com/fort-nix/nix-bitcoin/blob/master/modules/presets/hardened-extended.nix
{
  imports = [
    # keep-sorted start
    ./account-utils.nix # drop suid/guid changes from the config
    ./apparmor.nix # apparmor
    ./auditd.nix # auditd
    ./login-defs.nix # login.defs configuration
    ./pam.nix # pam configuration
    ./polkit.nix # polkit configuration
    ./run0.nix # run0 config
    ./ssh-tpm.nix # tpm-sealed ssh host keys
    ./u2f.nix # declarative u2f mappings
    # keep-sorted end
  ];
}
