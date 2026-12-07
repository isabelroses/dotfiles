{
  lib,
  config,
  ...
}:
let
  inherit (lib.lists) elem;
  inherit (lib.modules) mkIf;
in
{
  config = mkIf (elem "isabel" config.garden.system.users) {
    users.users.isabel = {
      openssh.authorizedKeys.keys = [
        "ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBKlMy+f3DQIlk4RFQ9qPz4zcoj/tNyZz3Xwqw0r7INz+P5TtkUL7RuO2H1f959MKgsDvWLiPqYSC1r+C51nVHfAOlIeJsPH6tjZVVhLz7533BqyCFXkdpqv28a30lV04Qw=="
        # TODO: drop once the P-384 key has rolled out everywhere
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMQDiHbMSinj8twL9cTgPOfI6OMexrTZyHX27T8gnMj2"
      ];
    };
  };
}
