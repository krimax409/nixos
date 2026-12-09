{
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # Без построчного вывода экспортируемых переменных.
    silent = true;

    config = {
      warn_timeout = "1h";
    };
  };
}
