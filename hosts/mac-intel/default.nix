{
  system = "x86_64-darwin";
  username = "lucas";
  modules = [
    ./media.nix
    {
      # Match the existing Intel installation and leave Homebrew untouched.
      ids.gids.nixbld = 30000;
      homebrew.enable = false;
    }
  ];
}
