{
  pkgs,
  myPkgs,
  inputs,
  ...
}:
{
  programs.neovim = {
    enable = true;
    # package = inputs.neovim-nightly-overlay.packages.${pkgs.stdenv.hostPlatform.system}.default;
    withPython3 = false;
    withRuby = false;
    withNodeJs = false;
    withPerl = false;

    extraPackages = with pkgs; [
      lua-language-server
      stylua
      nixd
      ty
      rust-analyzer
      tinymist
      websocat
      mpls
      typescript
      uiua
      glsl_analyzer
      ruff
      shfmt
      shellcheck
      nixfmt
      terraform-ls
      taplo
      # pyrefly
      # zuban
      yamlfix
      myPkgs.pytest-language-server
      # nimlangserver
      # nimlsp
      shader-slang
    ];

    plugins = with pkgs.vimPlugins; [
      typst-preview-nvim
      # nvim-parinfer
      # fff-nvim
      tiny-inline-diagnostic-nvim
      # vim-startuptime
      mini-nvim
      blink-cmp
      typescript-tools-nvim
      luasnip
      quicker-nvim
      vim-dispatch
      rustaceanvim
      # vim-suda   in nixos I never need this
      yazi-nvim
      (nvim-treesitter.withPlugins (ts: [
        ts.bash
        ts.c
        ts.css
        ts.cpp
        ts.csv
        ts.elixir
        ts.gitcommit
        ts.query
        ts.html
        ts.hurl
        ts.json
        ts.lua
        ts.markdown
        ts.markdown_inline
        ts.nix
        ts.nu
        ts.nim
        ts.python
        ts.regex
        ts.rust
        ts.sql
        ts.toml
        ts.typescript
        ts.terraform
        ts.typst
        ts.yaml
        ts.vimdoc
        ts.slang
      ]))
      lualine-nvim
      lualine-lsp-progress

      render-markdown-nvim
      # friendly-snippets
      gitsigns-nvim
      nvim-lint
      conform-nvim
      dial-nvim
      fzf-lua
      gitlinker-nvim

    ] ++ map
      (name: pkgs.vimUtils.buildVimPlugin {
        name = name;
        src = inputs.${name};
      })
      (builtins.filter (name: builtins.match "nvim-.*" name != null) (builtins.attrNames inputs));

    # Point to your init.lua configuration file
    initLua = # lua
      ''
        package.path = "${./lua}/?.lua;${./lua}/?/init.lua;" .. package.path
        require "my"
      '';

  };

  xdg.configFile = {
    "nvim/colors".source = ./colors;
    "nvim/plugin".source = ./plugin;
    "nvim/ftplugin".source = ./ftplugin;
  };

  # Create aliases for vim and vi
  home.shellAliases = {
    vim = "nvim";
    vi = "nvim";
  };
}
