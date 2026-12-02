{ user, ... }:
{
  nixpkgs.hostPlatform = "aarch64-darwin";
  nix.enable = false;

  system.primaryUser = user;
  system.stateVersion = 6;
  users.users.${user}.home = "/Users/${user}";

  programs.zsh.enable = true;

  homebrew = {
    enable = true;
    onActivation.cleanup = "none";
    taps = [ "basicmachines-co/basic-memory" ];
    brews = [ "basicmachines-co/basic-memory/basic-memory" ];
    casks = [
      "blender"
      "dbeaver-community"
      "docker-desktop"
      "drawio"
      "google-chrome"
      "hyper"
      "ngrok"
      "obsidian"
      "postman"
      "visual-studio-code"
    ];
  };
}
