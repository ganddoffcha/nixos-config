{ config, lib, pkgs, ... }:

let
  aiderVertex = pkgs.buildFHSEnv {
    name = "aider";
    targetPkgs = p: (with p; [
      python311
      python311Packages.pip
      python311Packages.virtualenv
      zlib
      glib
      gcc
      stdenv.cc.cc.lib
      git
    ]);
    runScript = pkgs.writeShellScript "aider-run" ''
      VENV="$HOME/.cache/aider-vertex-venv"

      # Download Aider and Vertex AI quietly on the first run
      if [ ! -d "$VENV" ]; then
        ${pkgs.python311}/bin/python3.11 -m venv "$VENV"
        "$VENV/bin/pip" install --quiet --upgrade pip setuptools wheel
        "$VENV/bin/pip" install --quiet aider-chat google-cloud-aiplatform
      fi

      # NTU Gemini Credentials (ready for when IT enables the API)
      export VERTEXAI_PROJECT="gcp-ntu-gemini-ent-a0ce"
      export VERTEXAI_LOCATION="asia-southeast1"

      # Launch Aider dynamically
      exec "$VENV/bin/aider" "$@"
    '';
  };
in

{
  # Allow unfree packages (vscode, spotify, etc.)
  nixpkgs.config.allowUnfree = true;

  home.username = "gc";
  home.homeDirectory = "/home/gc";
  home.stateVersion = "25.05";
  home.enableNixpkgsReleaseCheck = false;

  # ═══════════════════════════════════════════════════════════════════════
  # CATPPUCCIN — system-wide theming via catppuccin/nix
  # ═══════════════════════════════════════════════════════════════════════
  # Accent is hardcoded to "blue" as the system default for catppuccin/nix
  # modules (GTK, starship, delta, brave). The visible accent (Hyprland
  # borders, Waybar) is managed imperatively by the wallpaper script via
  # writable runtime files in ~/.config/catppuccin/ — no rebuild needed.
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "mocha";
    accent = "blue";
    cache.enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # PACKAGES — user-facing applications & tools
  # ═══════════════════════════════════════════════════════════════════════
  home.packages = with pkgs; [
    # ── Data Science ────────────────────────────────────────────────────
    R
    rPackages.dplyr
    rPackages.nycflights13

    # ── Editors ─────────────────────────────────────────────────────────
    neovim
    vscode

    # ── Browsers ────────────────────────────────────────────────────────
    qutebrowser

    # ── Terminals ───────────────────────────────────────────────────────
    kitty
    ghostty

    # ── Shell Tools ─────────────────────────────────────────────────────
    starship
    zoxide
    fzf
    fd
    wget
    direnv
    dash
    jetbrains-mono
    julia-mono

    # ── Modern CLI Tools ─────────────────────────────────────────────────
    scx.full
    eza
    bat
    ripgrep
    jq
    dust
    delta
    bottom
    atuin
    lazygit
    tealdeer
    nodejs
    procs
    xh
    zellij
    vivid

    # ── System Monitoring ───────────────────────────────────────────────
    fastfetch
    inxi
    powertop
    psmisc

    # ── File Management ─────────────────────────────────────────────────
    yazi
    ouch
    poppler-utils
    pdftk

    # ── Document Viewers ─────────────────────────────────────────────────
    jfbview  # framebuffer PDF viewer for TTY

    # ── Hyprland / Wayland ──────────────────────────────────────────────
    waybar
    mako
    gammastep
    hyprpaper
    hypridle
    hyprlock
    hyprpicker
    hyprpolkitagent
    bibata-cursors
    bemenu
    slurp
    grim
    wl-clipboard
    wf-recorder
    brightnessctl
    libnotify
    wdisplays
    wlr-randr
    # ── Media ───────────────────────────────────────────────────────────
    spotify
    mpv
    imv
    yt-dlp
    ffmpeg
    playerctl
    pulsemixer
    obs-studio
    openai-whisper

    # ── Graphics ────────────────────────────────────────────────────────
    gimp3
    imagemagick
    # ── Documents ───────────────────────────────────────────────────────
    texliveFull
    zathura

    # ── Music ───────────────────────────────────────────────────────────
    # musescore  # FIXME: broken in nixpkgs-unstable as of 2026-07-13
    #   makeCWrapper regression: --prefix/--set/--set-default are unknown args
    # muse-sounds-manager  # depends on broken musescore

    # ── Network ─────────────────────────────────────────────────────────
    speedtest-cli
    wireguard-tools
    blueman  # Bluetooth GUI manager (blueman-manager + tray applet)

    # ── Development ─────────────────────────────────────────────────────
    git
    gh
    antigravity-cli  # Google Antigravity agentic TUI CLI (`agy`)
    antigravity-ide  # Google Antigravity IDE (VS Code fork, `antigravity-ide`)
    (python3.withPackages (ps: with ps; [ playwright ]))  # python3 + playwright (argon daemon)
    elan
    openssl
    nss
    nssTools
    clinfo

    # ── Messaging ───────────────────────────────────────────────────────
    telegram-desktop

    # ── Fun ─────────────────────────────────────────────────────────────
    cmatrix
    prismlauncher

    # ── Qt Theming ──────────────────────────────────────────────────────
    qt6Packages.qtstyleplugin-kvantum
    catppuccin-kvantum
    kdePackages.qt6ct

    # ── Fonts ───────────────────────────────────────────────────────────
    noto-fonts
    noto-fonts-color-emoji
    font-awesome
    shanggu-fonts

    # Inject the Google Cloud Vertex AI dependency directly into Aider
    aiderVertex
    google-cloud-sdk
  ];

  # ── Proton GE (declarative Steam compatibility tool) ──────────────────
  home.file.".local/share/Steam/compatibilitytools.d/GE-Proton11-1".source = pkgs.proton-ge-bin.steamcompattool;

  # ═══════════════════════════════════════════════════════════════════════
  # CURSOR — managed declaratively instead of manual ~/.local/share/icons
  # ═══════════════════════════════════════════════════════════════════════
  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # FONTS
  # ═══════════════════════════════════════════════════════════════════════
  fonts.fontconfig = {
    enable = true;
    # Rendering — tuned for 2560×1600 @ 186 DPI LCD panel
    hinting = "slight";
    # Font families
    defaultFonts = {
      sansSerif = [ "Google Sans" "Shanggu Sans" ];
      serif = [ "Shanggu Serif" ];
      # JuliaMono — scientific/math monospace font with full Unicode math.
      # JetBrains Mono + Noto Sans Math are fallbacks.
      monospace = [ "JuliaMono" "Google Sans Mono" "JetBrains Mono" "Noto Sans Math" "Shanggu Mono" ];
      emoji     = [ "Noto Color Emoji" ];
    };
  };

  # ── Google Sans fonts (installed to ~/.local/share/fonts/) ─────────────
  xdg.dataFile."fonts/Google-Sans/GoogleSans-Bold.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-Bold.ttf;
  xdg.dataFile."fonts/Google-Sans/GoogleSans-BoldItalic.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-BoldItalic.ttf;
  xdg.dataFile."fonts/Google-Sans/GoogleSans-Italic.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-Italic.ttf;
  xdg.dataFile."fonts/Google-Sans/GoogleSans-Medium.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-Medium.ttf;
  xdg.dataFile."fonts/Google-Sans/GoogleSans-MediumItalic.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-MediumItalic.ttf;
  xdg.dataFile."fonts/Google-Sans/GoogleSans-Regular.ttf".source = ./dotfiles/fonts/Google-Sans/GoogleSans-Regular.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Bold.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Bold.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Italic.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Italic.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-Bold.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-Bold.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-Medium.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-Medium.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-SemiBold.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Italic-SemiBold.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Medium.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Medium.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-Regular.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-Regular.ttf;
  xdg.dataFile."fonts/Google-Sans-Mono/Google-Sans-Mono-SemiBold.ttf".source = ./dotfiles/fonts/Google-Sans-Mono/Google-Sans-Mono-SemiBold.ttf;

  # ═══════════════════════════════════════════════════════════════════════
  # GIT
  # ═══════════════════════════════════════════════════════════════════════
  programs.git = {
    enable = true;
    settings = {
      user.name = "gc";
      user.email = "gc@zephyrus";
      init.defaultBranch = "main";
      pull.rebase = true;
      core.pager = "delta";
      delta.navigate = true;
      delta.side-by-side = true;
      delta.line-numbers = true;
      interactive.diffFilter = "delta --color-only";
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # SHELL — Zsh with plugins
  # ═══════════════════════════════════════════════════════════════════════
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    syntaxHighlighting.highlighters = [ "main" "brackets" "pattern" ];
    syntaxHighlighting.styles = {
      command = "fg=#00ff00,bold";
      builtin = "fg=#00ff00";
      alias = "fg=#00ffff,bold";
      function = "fg=#0055ff,bold";
      "unknown-token" = "fg=#ff0000,bold";
      path = "fg=#ffffff,underline";
      globbing = "fg=#ffff00";
      "history-expansion" = "fg=#0055ff";
      "single-quoted-argument" = "fg=#ffff00";
      "double-quoted-argument" = "fg=#ffff00";
      "dollar-quoted-argument" = "fg=#ffff00";
      comment = "fg=#555555,bold";
      redirection = "fg=#ff00ff";
      default = "none";
    };
    history = {
      size = 10000;
      path = "${config.xdg.dataHome}/zsh/history";
    };
    initContent = ''
      # ── Aliases: modern replacements ─────────────────────────────────
      alias ls="eza --icons --group-directories-first"
      alias ll="eza -l --icons --group-directories-first --git"
      alias la="eza -la --icons --group-directories-first --git"
      alias lt="eza --tree --icons --level=2"
      alias cat="bat --paging=never"
      alias grep="rg"
      alias du="dust"
      alias ps="procs"
      alias top="btm"
      alias htop="btm"
      alias curl="xh"

    # ── API Keys ─────────────────────────────────────────────────────
    if [ -f "$HOME/.config/secrets/deepseek_key" ]; then
      export DEEPSEEK_API_KEY="$(cat "$HOME/.config/secrets/deepseek_key")"
    fi

    # ── Aider AI ─────────────────────────────────────────────────────
    alias deepseek="aider --model deepseek/deepseek-v4-pro --yes --auto-commits"
    alias gemini="aider --model vertex_ai/gemini-3.1-pro-preview --yes --auto-commits"

      # ── Colors ──────────────────────────────────────────────────────
      # Less colors (terminal pager)
      export LESS=R
      export LESS_TERMCAP_mb="$(printf '%b' '[1;31m')"
      export LESS_TERMCAP_md="$(printf '%b' '[1;36m')"
      export LESS_TERMCAP_me="$(printf '%b' '[0m')"
      export LESS_TERMCAP_so="$(printf '%b' '[01;44;33m')"
      export LESS_TERMCAP_se="$(printf '%b' '[0m')"
      export LESS_TERMCAP_us="$(printf '%b' '[1;32m')"
      export LESS_TERMCAP_ue="$(printf '%b' '[0m')"

      # vivid generates LS_COLORS for colored directory/file listings
      # Must export explicitly — vivid output is raw LS_COLORS value
      export LS_COLORS="$(vivid generate snazzy)"
      export BAT_THEME="Dracula"

      # ── Tool integrations ────────────────────────────────────────────
      # zoxide — smarter cd
      eval "$(zoxide init zsh)"

      # starship, direnv — already initialized by home-manager before initContent
      # fzf
      eval "$(fzf --zsh)"

      # atuin — shell history (must be after starship)
      eval "$(atuin init zsh --disable-up-arrow)"

      # yazi — preserve CWD on exit
      function yazi() {
        local tmp="$(mktemp -t "yazi-cwd.XXXXX")"
        command yazi "$@" --cwd-file="$tmp"
        if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
          cd -- "$cwd"
        fi
        rm -f -- "$tmp"
      }
    '';
    profileExtra = ''
      # Start Hyprland via uwsm (Wayland session manager)
      uwsm check may-start && uwsm start hyprland-uwsm.desktop
    '';
  };

  # ═══════════════════════════════════════════════════════════════════════
  # STARSHIP
  # ═══════════════════════════════════════════════════════════════════════
  programs.starship = {
    enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # DIRENV
  # ═══════════════════════════════════════════════════════════════════════
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # BRAVE — themed by catppuccin/nix chrome module (installs theme extension)
  # ═══════════════════════════════════════════════════════════════════════
  programs.brave.enable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # GTK — themed by catppuccin/nix module
  # ═══════════════════════════════════════════════════════════════════════
  gtk = {
    enable = true;
    font = {
      name = "Google Sans";
      size = 10;
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # ENVIRONMENT
  # ═══════════════════════════════════════════════════════════════════════
  home.sessionPath = [
    "$HOME/scripts"
  ];
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    TERMINAL = "ghostty";
    BROWSER = "brave";
    # XDG compliance — zsh looks for .zshrc here (login shells)
    ZDOTDIR = "${config.xdg.configHome}/zsh";
    # fzf
    FZF_DEFAULT_OPTS = "--layout=reverse --height 40%";
    # less colors
    LESS = "R";
    # QT / Java / Mozilla
    MOZ_USE_XINPUT2 = "1";
    _JAVA_AWT_WM_NONREPARENTING = "1";
    # Go
    GOPATH = "${config.xdg.dataHome}/go";
    GOMODCACHE = "${config.xdg.cacheHome}/go/mod";
    # Cargo
    CARGO_HOME = "${config.xdg.dataHome}/cargo";
    # Sudo
    SUDO_ASKPASS = "${config.home.homeDirectory}/.local/bin/dmenupass";
    # XDG compliance — move dotfiles out of ~/
    ZCOMPCACHE = "${config.xdg.cacheHome}/zsh/zcompdump";
    PYTHONPYCACHEPREFIX = "${config.xdg.cacheHome}/python";
    PYTHON_HISTORY = "${config.xdg.dataHome}/python_history";
    # Development tools
    ASDF_DATA_DIR = "${config.xdg.dataHome}/asdf";
    ELAN_HOME = "${config.xdg.dataHome}/elan";
    npm_config_cache = "${config.xdg.cacheHome}/npm";
    MONO_REGISTRY_PATH = "${config.xdg.dataHome}/mono";
    # GPU / driver caches
    CUDA_CACHE_PATH = "${config.xdg.cacheHome}/nvidia";
    __GL_SHADER_CACHE_DIR = "${config.xdg.cacheHome}/nvidia";
    # TeX Live
    TEXMFHOME = "${config.xdg.dataHome}/texmf";
    TEXMFVAR = "${config.xdg.cacheHome}/texlive/texmf-var";
    TEXMFCONFIG = "${config.xdg.configHome}/texlive/texmf-config";
    # Search ~/Documents/texnow/ recursively for leopard.sty etc.
    # The trailing // enables kpathsea recursive subdirectory search.
    TEXINPUTS = "${config.home.homeDirectory}/Documents/texnow//:";
    # Gaming — force SDL2 games to use native Wayland (Factorio, etc.)
    SDL_VIDEODRIVER = "wayland";
    # bemenu — Catppuccin Mocha colours
    # tb/tf=bg/fg, nb/nf=normal, hb/hf=highlight, sb/sf=selected, scb/scf=scrollbar
    # -W 1.0 = full width (matching waybar). --fn + -H match waybar height.
    BEMENU_OPTS = "--tb=#313244 --tf=#cdd6f4 --fb=#313244 --ff=#cdd6f4 --nb=#313244 --nf=#cdd6f4 --hb=#6c7086 --hf=#f9e2af --sb=#6c7086 --sf=#a6e3a1 --scb=#1e1e2e --scf=#6c7086 -W 1.0 --fn 'Google Sans 10' -H 22 -B 0";
    # Qt — use Kvantum SVG theme engine for Catppuccin theming
    QT_STYLE_OVERRIDE = "kvantum";
  };

  # ═══════════════════════════════════════════════════════════════════════
  # ZDOTDIR symlink — .zprofile sets ZDOTDIR=~/.config/zsh.
  # Symlink ~/.config/zsh/.zshrc → ~/.zshrc so both login and non-login
  # shells use the same home-manager managed config.
  # ═══════════════════════════════════════════════════════════════════════
  home.file.".config/zsh/.zshrc".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.zshrc";

  # ── ZDOTDIR .zprofile — login shell only, starts Hyprland via uwsm ─────
  xdg.configFile."zsh/.zprofile".source = ./dotfiles/zsh/.zprofile;

  # ═══════════════════════════════════════════════════════════════════════
  # DOTFILES — declaratively managed config files (Nix store symlinks)
  # ═══════════════════════════════════════════════════════════════════════
  # Colours are hardcoded for Catppuccin Mocha (no more base16 placeholders).
  # Multi-theme runtime switching has been removed in favour of catppuccin/nix.

  # ── Hyprland ──────────────────────────────────────────────────────────
  # Hyprland 0.56+ prefers the Lua config format; the legacy .conf format
  # is deprecated and will be removed in a future update.
  # Accent border colour is applied imperatively at startup (exec-once reads
  # ~/.config/catppuccin/current-accent-hex). User keybinds live in the
  # writable ~/.config/hypr/bindings.lua (dofile'd by hyprland.lua).
  xdg.configFile."hypr/hyprland.lua".source = ./dotfiles/hypr/hyprland.lua;
  xdg.configFile."hypr/hypridle.conf".text = ''
    general {
        lock_cmd = pidof hyprlock || hyprlock
        # Ensure hyprlock has acquired the Wayland lock and created its render surface before sleeping
        before_sleep_cmd = ${pkgs.systemd}/bin/loginctl lock-session; ${pkgs.coreutils}/bin/sleep 1
        after_sleep_cmd = hyprctl dispatch dpms on; ${pkgs.procps}/bin/pkill -9 -x hyprlock; ${pkgs.coreutils}/bin/sleep 1; ${pkgs.systemd}/bin/loginctl lock-session
    }

    listener {
        timeout = 150
        on-timeout = ${pkgs.brightnessctl}/bin/brightnessctl -s set 10
        on-resume = ${pkgs.brightnessctl}/bin/brightnessctl -r
    }

    listener {
        timeout = 150
        on-timeout = ${pkgs.brightnessctl}/bin/brightnessctl -sd rgb:kbd_backlight set 0
        on-resume = ${pkgs.brightnessctl}/bin/brightnessctl -rd rgb:kbd_backlight
    }

    listener {
        timeout = 300
        on-timeout = ${pkgs.systemd}/bin/loginctl lock-session
    }

    listener {
        timeout = 330
        on-timeout = hyprctl dispatch dpms off
        on-resume = hyprctl dispatch dpms on && ${pkgs.brightnessctl}/bin/brightnessctl -r
    }

    listener {
        timeout = 1800
        on-timeout = ${pkgs.systemd}/bin/systemctl suspend-then-hibernate
    }
  '';
  # AC power config — no idle-triggered actions. Hibernate/suspend still locks.
  xdg.configFile."hypr/hypridle-ac.conf".text = ''
    general {
        lock_cmd = pidof hyprlock || hyprlock
        before_sleep_cmd = ${pkgs.systemd}/bin/loginctl lock-session; ${pkgs.coreutils}/bin/sleep 1
        after_sleep_cmd = hyprctl dispatch dpms on; ${pkgs.procps}/bin/pkill -9 -x hyprlock; ${pkgs.coreutils}/bin/sleep 1; ${pkgs.systemd}/bin/loginctl lock-session
    }
  '';
  xdg.configFile."hypr/hyprlock.conf".source = ./dotfiles/hypr/hyprlock.conf;

  # ── Waybar ────────────────────────────────────────────────────────────
  xdg.configFile."waybar/config.jsonc".source = ./dotfiles/waybar/config.jsonc;
  # waybar/style.css uses @import for accent — the imported file is writable.
  xdg.configFile."waybar/style.css".source = ./dotfiles/waybar/style.css;

  # Waybar auto-start: override the package's waybar.service, which uses
  # Requisite=graphical-session.target. With uwsm, Requisite is fragile —
  # it fails the start when graphical-session.target isn't *already* active
  # at the exact moment the unit is checked (a race that left the bar
  # missing after relogin on 2026-09-28). Requires= pulls the target in and
  # waits, matching the hyprpaper.service pattern which has always worked.
  systemd.user.services.waybar = {
    Unit = {
      Description = "Highly customizable Wayland bar for Sway and Wlroots based compositors.";
      PartOf = [ "graphical-session.target" ];
      Requires = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.waybar}/bin/waybar";
      ExecReload = "${pkgs.procps}/bin/kill -SIGUSR2 $MAINPID";
      Restart = "on-failure";
      Slice = "session.slice";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # ── Terminal ──────────────────────────────────────────────────────────
  xdg.configFile."kitty/kitty.conf".source = ./dotfiles/kitty/kitty.conf;
  xdg.configFile."ghostty/config".source = ./dotfiles/ghostty/config;

  # ── Notifications ─────────────────────────────────────────────────────
  xdg.configFile."mako/config".source = ./dotfiles/mako/config;

  # ── LaTeX ─────────────────────────────────────────────────────────────
  xdg.configFile."latexmk/latexmkrc".source = ./dotfiles/latexmk/latexmkrc;

  # ── Screen color temperature ──────────────────────────────────────────
  xdg.configFile."gammastep/config.ini".source = ./dotfiles/gammastep/config.ini;

  # ── Workspace root files ──────────────────────────────────────────────
  # .clinerules, memory-strategy.md, SYSTEM.md are real files in ~/
  # (not home-manager symlinks) — Nix store symlinks are read-only
  # and break on garbage collection.  Source copies in dotfiles/ for VC.

  # ── Scripts ───────────────────────────────────────────────────────────
  home.file."scripts/compiler".source = ./dotfiles/scripts/compiler;
  home.file."scripts/getcomproot".source = ./dotfiles/scripts/getcomproot;
  home.file."scripts/hotspot".source = ./dotfiles/scripts/hotspot;
  home.file."scripts/opout".source = ./dotfiles/scripts/opout;
  home.file."scripts/sp".source = ./dotfiles/scripts/sp;
  home.file."scripts/texnow".source = ./dotfiles/scripts/texnow;
  home.file."scripts/toggle_touchpad" = {
    source = ./dotfiles/scripts/toggle_touchpad;
    executable = true;
  };
  home.file."scripts/auto-touchpad" = {
    source = ./dotfiles/scripts/auto-touchpad;
    executable = true;
  };
  home.file."scripts/yazi_picker".source = ./dotfiles/scripts/yazi_picker;
  home.file."scripts/bemenu-run" = {
    source = ./dotfiles/scripts/bemenu-run;
    executable = true;
  };
  home.file."scripts/bemenu" = {
    source = ./dotfiles/scripts/bemenu;
    executable = true;
  };
  home.file."scripts/wallpaper" = {
    source = ./dotfiles/scripts/wallpaper;
    executable = true;
  };
  home.file."scripts/theme" = {
    source = ./dotfiles/scripts/theme;
    executable = true;
  };
  home.file.".local/bin/dmenupass" = {
    source = ./dotfiles/scripts/dmenupass;
    executable = true;
  };

  # ── App configs ───────────────────────────────────────────────────────
  xdg.configFile."nvim/init.lua".source = ./dotfiles/nvim/init.lua;
  xdg.configFile."nvim/lua/user/options.lua".source = ./dotfiles/nvim/lua/user/options.lua;
  xdg.configFile."nvim/lua/user/keymaps.lua".source = ./dotfiles/nvim/lua/user/keymaps.lua;
  xdg.configFile."nvim/lua/user/autocmds.lua".source = ./dotfiles/nvim/lua/user/autocmds.lua;
  xdg.configFile."nvim/lua/user/plugins.lua".source = ./dotfiles/nvim/lua/user/plugins.lua;
  xdg.configFile."nvim/colors/base16-stylix.vim".source = ./dotfiles/nvim/colors/base16-stylix.vim;
  # Override Catppuccin's invisible Conceal highlight (guifg matches guibg).
  # after/plugin/ runs AFTER all plugins, ensuring the override sticks.
  xdg.configFile."nvim/after/plugin/conceal.lua".source = ./dotfiles/nvim/after/plugin/conceal.lua;
  xdg.configFile."qutebrowser/config.py".source = ./dotfiles/qutebrowser/config.py;
  xdg.configFile."yazi/yazi.toml".source = ./dotfiles/yazi/yazi.toml;
  xdg.configFile."yazi/theme.toml".source = ./dotfiles/yazi/theme.toml;
  xdg.configFile."zathura/zathurarc".source = ./dotfiles/zathura/zathurarc;
  xdg.configFile."mpv/mpv.conf".source = ./dotfiles/mpv/mpv.conf;
  # Prevent the ALC285 analog sink from suspending. WirePlumber defaults to
  # 5s of silence before suspending the ALSA node; resuming it is slow on this
  # ASUS (multi-second delay, occasionally minutes) — keep it awake so
  # mpv/audio starts instantly.
  xdg.configFile."wireplumber/wireplumber.conf.d/51-disable-suspend.conf".text = ''
    monitor.alsa.rules = [
      {
        matches = [
          { node.name = "alsa_output.*" }
        ]
        actions = {
          update-props = {
            session.suspend-timeout-seconds = 0
          }
        }
      }
    ]
  '';

  # ── Qt / Kvantum theming ──────────────────────────────────────────────
  xdg.configFile."Kvantum/kvantum.kvconfig".text = ''
    [General]
    theme=catppuccin-frappe-blue
  '';

  # ── MIME associations ──────────────────────────────────────────────────
  xdg.configFile."mimeapps.list".source = ./dotfiles/mimeapps.list;

  # ── Default application handlers — generated from Nix, no raw files ────
  xdg.desktopEntries = {
    # ── Terminal-based handlers (ghostty wrapper needed because
    # NixOS xdg-open does not respect Terminal=true in .desktop files) ────
    text = {
      name = "Text editor";
      exec = "ghostty -e nvim %F";
      mimeType = [ "text/plain" "text/x-shellscript" "text/markdown" "text/x-makefile" "text/x-csrc" "text/x-python" ];
      noDisplay = true;
    };
    file = {
      name = "File manager";
      exec = "ghostty -e yazi %F";
      mimeType = [ "inode/directory" "application/zip" "application/x-tar" "application/gzip" "application/x-xz" "application/x-7z-compressed" "application/x-rar" "application/x-bzip2" ];
      noDisplay = true;
    };
  };
  # Images use package imv.desktop (%F, 15 MIME types)
  # PDF/EPUB/comics use package org.pwmt.zathura-pdf-mupdf.desktop

  # ═══════════════════════════════════════════════════════════════════════
  # POWER MANAGEMENT — auto-switch compositor settings on AC state change
  # ═══════════════════════════════════════════════════════════════════════
  home.file."scripts/auto-refresh" = {
    source = ./dotfiles/scripts/auto-refresh;
    executable = true;
  };
  home.file."scripts/rebuild" = {
    source = ./dotfiles/scripts/rebuild;
    executable = true;
  };

  systemd.user.services.auto-refresh = {
    Unit = {
      Description = "Auto-switch power profile based on AC status";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "%h/scripts/auto-refresh";
    };
  };

  systemd.user.timers.auto-refresh = {
    Unit = {
      Description = "Auto-refresh power profile poller (fallback)";
    };
    Timer = {
      OnActiveSec = "2s";
      OnUnitActiveSec = "30s";  # udev triggers instant; timer is fallback
    };
    Install = {
      WantedBy = [ "timers.target" ];
    };
  };

  # Instant trigger via udev → flag file → path unit
  systemd.user.paths.auto-refresh-instant = {
    Unit = {
      Description = "Watch for power supply changes (udev flag)";
    };
    Path = {
      PathChanged = "/tmp/power-supply-event";
      Unit = "auto-refresh.service";
    };
    Install = {
      WantedBy = [ "paths.target" ];
    };
  };

  # ── Touchpad auto-disable on external mouse ──────────────────────────
  # udev (system) touches /tmp/mouse-event on input add/remove → this path
  # unit triggers the oneshot, which queries udev for an external mouse and
  # toggles the touchpad via the Hyprland Lua API. A timer provides the
  # initial run at login plus a fallback poll.
  systemd.user.services.auto-touchpad = {
    Unit = {
      Description = "Auto-disable touchpad while an external mouse is plugged in";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "%h/scripts/auto-touchpad";
    };
  };

  systemd.user.timers.auto-touchpad = {
    Unit = {
      Description = "Touchpad auto-disable poller (fallback)";
    };
    Timer = {
      OnActiveSec = "2s";
      OnUnitActiveSec = "60s";  # udev triggers instant; timer is fallback
    };
    Install = {
      WantedBy = [ "timers.target" ];
    };
  };

  systemd.user.paths.auto-touchpad-instant = {
    Unit = {
      Description = "Watch for mouse plug/unplug (udev flag)";
    };
    Path = {
      PathChanged = "/tmp/mouse-event";
      Unit = "auto-touchpad.service";
    };
    Install = {
      WantedBy = [ "paths.target" ];
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # IDLE MANAGEMENT — screen dim, lock, suspend on inactivity
  # ═══════════════════════════════════════════════════════════════════════
  systemd.user.services.hypridle = {
    Unit = {
      Description = "Hypridle idle daemon";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.hypridle}/bin/hypridle -c %h/.config/hypr/hypridle-active.conf";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # DESKTOP SERVICES — notification daemon, screen temperature
  # Moved from hyprland exec-once to systemd for declarative reproducibility
  # ═══════════════════════════════════════════════════════════════════════
  systemd.user.services.mako = {
    Unit = {
      Description = "Mako notification daemon";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.mako}/bin/mako";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.gammastep = {
    Unit = {
      Description = "Gammastep screen colour temperature";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.gammastep}/bin/gammastep";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # hyprpaper must be a systemd service (not a stale package symlink) —
  # the old ~/.config/systemd/user/hyprpaper.service symlink pointed at a
  # GC'd store path (hyprpaper-0.7.5), so systemd marked the unit "bad"
  # and the wallpaper daemon never started. Declaring it here regenerates
  # a correct unit on every rebuild.
  systemd.user.services.hyprpaper = {
    Unit = {
      Description = "Fast, IPC-controlled wallpaper utility for Hyprland.";
      Documentation = "https://wiki.hyprland.org/Hypr-Ecosystem/hyprpaper/";
      PartOf = [ "graphical-session.target" ];
      Requires = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.hyprpaper}/bin/hyprpaper";
      Slice = "session.slice";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # Same stale-symlink issue as hyprpaper — hyprpolkitagent.service pointed
  # at a GC'd store path. Declared here for the same reason.
  systemd.user.services.hyprpolkitagent = {
    Unit = {
      Description = "Hyprland Polkit Authentication Agent";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
      Slice = "session.slice";
      TimeoutStopSec = "5sec";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.random-wallpaper = {
    Unit = {
      Description = "Set a random wallpaper at login";
      After = [ "graphical-session.target" "hyprpaper.service" ];
      Wants = [ "hyprpaper.service" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash %h/scripts/wallpaper -r";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # POST-REBUILD — run auto-refresh after home-manager activation so
  # the monitor mode is corrected immediately (Hyprland config reloads
  # during rebuild can reset it to the wrong refresh rate).
  # Also bootstrap hypridle-active.conf on first install.
  # ═══════════════════════════════════════════════════════════════════════
  home.activation = lib.mkAfter {
    autoRefresh = ''
      if [ -x "$HOME/scripts/auto-refresh" ]; then
        "$HOME/scripts/auto-refresh" || true
      fi
    '';
    autoTouchpad = ''
      if [ -x "$HOME/scripts/auto-touchpad" ]; then
        "$HOME/scripts/auto-touchpad" || true
      fi
    '';
    bootstrapHypridle = ''
      if [ ! -f "$HOME/.config/hypr/hypridle-active.conf" ]; then
        mkdir -p "$HOME/.config/hypr"
        cp "$HOME/.config/hypr/hypridle.conf" "$HOME/.config/hypr/hypridle-active.conf"
      fi
    '';
    # Generate bemenu env on first install so wrappers have colours
    # (theme script also writes this on theme switch, but activation covers
    #  the initial install case).
    bemenuEnv = ''
      mkdir -p "$HOME/.config/bemenu"
      cat > "$HOME/.config/bemenu/env" <<'BEMENU_EOF'
# Generated by home-manager activation — do not edit
BEMENU_OPTS="--tb=#313244 --tf=#cdd6f4 --fb=#313244 --ff=#cdd6f4 --nb=#313244 --nf=#cdd6f4 --hb=#6c7086 --hf=#f9e2af --sb=#6c7086 --sf=#a6e3a1 --scb=#1e1e2e --scf=#6c7086 -W 1.0 --fn 'Google Sans 10' -H 22 -B 0"
BEMENU_EOF
    '';
    # Bootstrap Catppuccin runtime state directory with default (blue) accent.
    # These files are writable at runtime — the wallpaper script updates them
    # live without needing a rebuild. Only created if they don't already exist.
    bootstrapCatppuccin = ''
      mkdir -p "$HOME/.config/catppuccin"
      if [ ! -f "$HOME/.config/catppuccin/current-accent" ]; then
        echo -n "blue" > "$HOME/.config/catppuccin/current-accent"
      fi
      if [ ! -f "$HOME/.config/catppuccin/current-accent-hex" ]; then
        echo -n "89b4fa" > "$HOME/.config/catppuccin/current-accent-hex"
      fi
      if [ ! -f "$HOME/.config/catppuccin/current-wallpaper" ]; then
        echo -n "rheinfall.jpg" > "$HOME/.config/catppuccin/current-wallpaper"
      fi
      if [ ! -f "$HOME/.config/catppuccin/waybar-accent.css" ]; then
        cat > "$HOME/.config/catppuccin/waybar-accent.css" <<'CSS_EOF'
/* Generated by home-manager activation — wallpaper script will update this
 * Imported by waybar/style.css via: @import url("file:///home/gc/.config/catppuccin/waybar-accent.css");
 */
@define-color accent #89b4fa;
CSS_EOF
      fi
    '';
  };

  # ═══════════════════════════════════════════════════════════════════════
  # SELF-MANAGEMENT
  # ═══════════════════════════════════════════════════════════════════════
  programs.home-manager.enable = true;
}
