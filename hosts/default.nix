{
  darwin = {
    mac-arm = import ./mac-arm;
    mac-intel = import ./mac-intel;
  };
  home.ubuntu = import ./ubuntu;
}
