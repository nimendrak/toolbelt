{ config, lib, pkgs, user, ... }:
let
  toolbelt = "${config.home.homeDirectory}/nyk.codes/toolbelt";
  agents = config.lib.file.mkOutOfStoreSymlink "${toolbelt}/global/AGENTS.md";
in
{
  home.stateVersion = "25.11";
  home.username = user;
  home.homeDirectory = "/Users/${user}";

  home.packages = with pkgs; [
    age
    bash
    bun
    cargo
    cloudflared
    crane
    ffmpeg
    fnm
    gitleaks
    gnumake
    go
    golangci-lint
    kubectl
    kubernetes-helm
    kubectx
    libpq
    nodejs
    pnpm
    python312
    rustc
    sops
    tree
    uv
    yq-go
  ];

  home.sessionPath = [ "$HOME/.local/bin" ];

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    oh-my-zsh = {
      enable = true;
      theme = "robbyrussell";
      plugins = [ "git" ];
    };
  };

  programs.git = {
    enable = true;
    settings.user.name = "Nimendra Kariyawasam";
    settings.http.postBuffer = 524288000;
    includes = [ { path = "~/.config/git/local"; } ];
  };

  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;
  };

  home.file.".codex/AGENTS.md".source = agents;
  home.file.".config/opencode/AGENTS.md".source = agents;

  home.activation.toolbelt = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -d "${toolbelt}" ]; then
      ${pkgs.git}/bin/git -C "${toolbelt}" config core.hooksPath .githooks
      PATH="${pkgs.git}/bin:$PATH" "${toolbelt}/scripts/link-skills.sh"
      claude_md="$HOME/.claude/CLAUDE.md"
      import="@~/nyk.codes/toolbelt/global/AGENTS.md"
      mkdir -p "$HOME/.claude"
      touch "$claude_md"
      if ! grep -qxF "$import" "$claude_md"; then
        printf '%s\n\n' "$import" | cat - "$claude_md" > "$claude_md.tmp"
        mv "$claude_md.tmp" "$claude_md"
      fi
    else
      echo "toolbelt not found at ${toolbelt}; clone it there to link skills and AGENTS.md" >&2
    fi
  '';
}
