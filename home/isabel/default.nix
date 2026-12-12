{
  imports = [
    ./all-modules.nix # all the modules i need
    ./packages.nix # a top-level list of packages

    # keep-sorted start
    ./atuin.nix
    ./bat.nix
    ./catppuccin.nix
    ./chromium.nix
    ./cursors.nix
    ./direnv.nix
    ./eza.nix
    ./fd.nix
    ./fish.nix
    ./fonts.nix
    ./fzf.nix
    ./gh.nix
    ./ghostty.nix
    ./git.nix
    ./gtk.nix
    ./hyprland
    ./izrss.nix
    ./jj.nix
    ./lazygit.nix
    ./lethe.nix
    ./man.nix
    ./mpv.nix
    ./nix-your-shell.nix
    ./obs.nix
    ./qt.nix
    ./quickshell.nix
    ./ripgrep.nix
    ./rnnoise.nix
    ./slop.nix
    ./sops.nix
    ./spotify.nix
    ./ssh.nix
    ./starship.nix
    ./vicinae.nix
    ./zoxide.nix
    # keep-sorted end
  ];
}
