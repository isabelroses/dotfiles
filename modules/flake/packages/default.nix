# I would highly advise you do not use my flake as an input and instead you vendor this
# if you want to use this code.
{ pkgs, inputs, ... }:
removeAttrs (pkgs.lib.customisation.makeScope pkgs.newScope (self: {
  inherit inputs;

  # keep-sorted start block=yes newline_separated=yes
  cmp-stats = self.callPackage ./cmp-stats/package.nix { };

  docs = self.callPackage ./docs/package.nix { };

  fleetdoc = self.callPackage ./docs/fleet.nix { };

  # nixpkgs' own would bring its own yt-dlp
  gallery-dl = pkgs.gallery-dl.override { inherit (self) yt-dlp; };

  gup = self.callPackage ./gup/package.nix { };

  izshell = self.callPackage ./izshell/package.nix { };

  iztaller = self.callPackage ./iztaller/package.nix {
    nix = inputs.izlix.packages.${pkgs.stdenv.hostPlatform.system}.lix;
  };

  libdoc = self.callPackage ./docs/lib.nix { };

  mushroom-strategy = self.callPackage ./mushroom-strategy/package.nix { };

  optiondoc = self.callPackage ./docs/options.nix { };

  topology = self.callPackage ./topology/package.nix { };

  update-pins = self.callPackage ./update-pins/package.nix { };

  # the scope's own yt-dlp would recurse, so take the nixpkgs one
  yt-dlp = self.callPackage ./yt-dlp/package.nix { inherit (pkgs) yt-dlp; };
  # keep-sorted end
})) [ "inputs" ]
