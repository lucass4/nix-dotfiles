{ pkgs, ... }:
{
  home.packages = with pkgs; [
    awscli2
    ssm-session-manager-plugin
    sops
    trufflehog

    tgswitch
    tfswitch
    tflint
    terraform-docs
    terraform-ls
  ];

  home.shellAliases = {
    tg = "terragrunt";
    tf = "terraform";
  };
}
