{
  lib,
  self,
  config,
  ...
}:
let
  inherit (lib.modules) mkIf;
  inherit (self.lib) mkSecret mkService;

  cfg = config.garden.services.blahaj;
in
{
  imports = [ (mkService "blahaj" { }) ];

  config = mkIf cfg.enable {
    sops.secrets.blahaj-env = mkSecret {
      file = "blahaj";
      key = "env";
    };

    services.blahaj = {
      enable = true;
      environmentFile = config.sops.secrets.blahaj-env.path;
    };
  };
}
