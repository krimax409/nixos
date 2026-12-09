{
  programs.neovim = {
    enable = true;
    vimAlias = true;
    # Плагинов на Python/Ruby нет — провайдеры не нужны (новый дефолт HM).
    withPython3 = false;
    withRuby = false;
  };
}
