{ pkgs, user, ... }:
{
  homebrew.casks = [ "aws-vpn-client" ];

  home-manager.users.${user} = {
    home.packages = with pkgs; [
      argo-workflows
      argocd
      awscli2
      google-cloud-sdk
    ];

    programs.git.settings.url = {
      "git@ssh.bitbucket.org:razersw/".insteadOf = "https://bitbucket.org/razersw/";
      "git@ssh.bitbucket.org:".insteadOf = "git@bitbucket.org:";
    };

    programs.zsh.initContent = ''
      aliases_path="$HOME/Razer-AI/work-lab/zsh_aliases.sh"
      if [ -f "$aliases_path" ]; then
        source "$aliases_path"
        rlz() { source "$aliases_path"; }
      fi
      if (( $+aliases[devtools] )); then
        devtools
      fi
    '';
  };
}
