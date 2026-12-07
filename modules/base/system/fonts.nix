{
  lib,
  pkgs,
  ...
}:
{
  fonts.packages = lib.attrsets.attrValues {
    inherit (pkgs)
      corefonts

      source-sans
      source-serif
      bodoni-moda # hermit display serif, for titles

      dejavu_fonts

      noto-fonts

      # fonts for none latin languages
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif

      # install some emoji fonts
      twemoji-color-font
      noto-fonts-color-emoji
      material-icons
      material-design-icons
      ;

    # hermit ui type
    plex-mono = pkgs.ibm-plex.override { families = [ "mono" ]; };

    inherit (pkgs.nerd-fonts) symbols-only;
  };
}
