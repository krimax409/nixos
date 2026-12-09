{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ## IDE
    zed-editor

    ## Lsp
    nixd # nix

    ## formating
    shfmt
    treefmt
    nixfmt

    ## C / C++
    gcc
    gdb
    gef
    cmake
    gnumake
    valgrind
    llvmPackages_20.clang-tools

    ## Go
    go
    gopls
    delve
    golangci-lint
    gofumpt

    ## Rust
    rustc
    cargo
    rust-analyzer
    clippy
    rustfmt
    cargo-watch
    cargo-nextest

    ## JavaScript / TypeScript
    nodejs # node, npm, npx
    pnpm
    bun
    typescript # tsc
    typescript-language-server
    vscode-langservers-extracted # eslint, html, css, json LSP
    biome # linter + formatter
    prettier
    nodemon

    ## Native deps (used by Rust/Go CGO)
    # openssl comes from cli.nix; linking needs openssl.dev from a project devShell
    pkg-config

    ## Python
    (python3.withPackages (ps: [ ps.ipython ]))
    uv # Python package installer and resolver
  ];
}
