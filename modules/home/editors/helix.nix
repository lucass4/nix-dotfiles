{ pkgs, ... }:
let
  # Preserve Helix's built-in language metadata and change only the formatter
  # and the language server selected from the packaged defaults.
  prettierLang = { name, server ? "typescript-language-server" }: {
    inherit name;
    language-servers = [ server ];
    formatter = {
      command = "${pkgs.prettier}/bin/prettier";
      args = [ "--stdin-filepath" "%{buffer_name}" ];
    };
    auto-format = true;
  };
in
{
  programs.helix = {
    enable = true;
    package = pkgs.helix;

    settings = {
      theme = "catppuccin_mocha";

      editor = {
        scrolloff = 5;
        mouse = true;
        middle-click-paste = true;
        clipboard-provider = "pasteboard";
        scroll-lines = 3;
        line-number = "absolute";
        cursorline = true;
        cursorcolumn = false;
        gutters = [ "diagnostics" "spacer" "line-numbers" "spacer" "diff" ];
        auto-completion = true;
        auto-format = true;
        idle-timeout = 250;
        completion-timeout = 5;
        preview-completion-insert = true;
        completion-trigger-len = 2;
        completion-replace = true;
        auto-info = true;
        true-color = true;
        undercurl = false;
        rulers = [ 120 ];
        bufferline = "always";
        color-modes = true;
        text-width = 80;
        default-line-ending = "native";
        insert-final-newline = true;
        popup-border = "all";
        indent-heuristic = "hybrid";
        jump-label-alphabet = "abcdefghijklmnopqrstuvwxyz";

        statusline = {
          left = [ "mode" "spinner" ];
          center = [
            "file-name"
            "read-only-indicator"
            "file-modification-indicator"
          ];
          right = [
            "diagnostics"
            "selections"
            "position"
            "file-encoding"
            "file-line-ending"
            "file-type"
          ];
          separator = " ";
          mode = {
            normal = "NORMAL";
            insert = "INSERT";
            select = "SELECT";
          };
        };

        auto-pairs = true;

        cursor-shape = {
          insert = "bar";
          normal = "block";
          select = "underline";
        };
        file-picker.hidden = false;

        indent-guides = {
          character = "╎";
          render = true;
        };
        lsp = {
          display-messages = true;
        };
        end-of-line-diagnostics = "hint";
        inline-diagnostics.cursor-line = "warning";
      };

      keys.normal = {
        # Keep Helix's built-in picker, rename, window, and redo workflows.
        "space".q = ":q";
        "space".t.h = ":toggle lsp.display-inlay-hints";
        # External tools live under Space+x instead of replacing built-ins.
        "space".x = {
          s = [
            ":write-all"
            ":insert-output scooter --no-stdin >/dev/tty"
            ":redraw"
            ":reload-all"
          ];
          g = [
            ":write-all"
            ":insert-output lazygit >/dev/tty"
            ":redraw"
            ":reload-all"
          ];
          y = [
            ":set mouse false"
            # Use a unique chooser file and a Helix-process-scoped link so
            # concurrent editor sessions cannot overwrite each other's picks.
            ''
              :insert-output chooser="$(${pkgs.coreutils}/bin/mktemp --tmpdir=/tmp helix-yazi.XXXXXX)"; link="/tmp/helix-yazi-$PPID"; ${pkgs.coreutils}/bin/ln -sf "$chooser" "$link"; yazi "%{buffer_name}" --chooser-file="$chooser" >/dev/tty''
            ":redraw"
            ":set mouse true"
            '':open %sh{printf "%%s" "/tmp/helix-yazi-$PPID"}''
            "select_all"
            "split_selection_on_newline"
            "goto_file"
            '':buffer-close! %sh{printf "%%s" "/tmp/helix-yazi-$PPID"}''
            ''
              :sh link="/tmp/helix-yazi-$PPID"; chooser="$(${pkgs.coreutils}/bin/readlink "$link")"; ${pkgs.coreutils}/bin/rm -f "$chooser" "$link"''
          ];
        };
        "Y" = "yank_to_clipboard";
        "p" = "paste_after";
        "P" = "paste_before";
      };
    };

    languages = {
      language = [
        {
          name = "rust";
          formatter = { command = "${pkgs.rustfmt}/bin/rustfmt"; };
        }
        {
          name = "python";
          language-servers = [ "pyright" ];
          auto-format = true;
          formatter = {
            command = "${pkgs.black}/bin/black";
            args = [ "-" ];
          };
        }
        {
          name = "go";
          language-servers = [ "gopls" ];
        }
        {
          name = "bash";
          auto-format = true;
          formatter = { command = "${pkgs.shfmt}/bin/shfmt"; };
        }
        {
          name = "yaml";
          language-servers = [ "yaml-language-server" ];
          auto-format = true;
          formatter = {
            command = "${pkgs.prettier}/bin/prettier";
            args = [ "--parser" "yaml" ];
          };
        }
        {
          name = "nix";
          language-servers = [ "nil" ];
          auto-format = true;
          formatter = { command = "${pkgs.nixpkgs-fmt}/bin/nixpkgs-fmt"; };
        }
        {
          name = "lua";
          language-servers = [ "lua-language-server" ];
          auto-format = true;
          formatter = {
            command = "${pkgs.stylua}/bin/stylua";
            args = [
              "--search-parent-directories"
              "--stdin-filepath"
              "%{buffer_name}"
              "-"
            ];
          };
        }
        {
          name = "markdown";
          language-servers = [ "marksman" ];
        }
        {
          name = "toml";
          language-servers = [ "taplo" ];
          auto-format = true;
        }
        (prettierLang { name = "html"; server = "vscode-html-language-server"; })
        (prettierLang { name = "css"; server = "vscode-css-language-server"; })
        (prettierLang { name = "typescript"; })
        (prettierLang { name = "tsx"; })
        (prettierLang { name = "javascript"; })
        (prettierLang { name = "jsx"; })
      ];
    };

    extraPackages = with pkgs; [
      # Language Servers
      rust-analyzer
      pyright
      terraform-ls
      gopls
      bash-language-server
      dockerfile-language-server
      yaml-language-server
      nil
      lua-language-server
      marksman
      taplo
      vscode-langservers-extracted
      typescript-language-server

      # Formatters
      nixpkgs-fmt
      rustfmt
      black
      shfmt
      stylua
      prettier
    ];
  };
}
