{ config, pkgs, lib, isDarwin, bunPinned ? pkgs.bun, ... }:

let
  # Get from environment, with fallback for pure evaluation
  envUser = builtins.getEnv "USER";
  envHome = builtins.getEnv "HOME";
  envDotfilesDir = builtins.getEnv "DOTFILES_DIR";
  envPwd = builtins.getEnv "PWD";
  
  username = if envUser != "" then envUser else "cfraser";
  homeDirectory = if envHome != "" then envHome else
    (if isDarwin then "/Users/${username}" else "/home/${username}");
  dotfilesDirectory =
    if envDotfilesDir != "" then envDotfilesDir
    else if envPwd != "" then envPwd
    else "${homeDirectory}/dotfiles";

  # fzf-tab ships a prebuilt binary module whose RUNPATH points at glibc 2.42.
  # Hosts on glibc 2.41 can't load it, so fzf-tab nags to rebuild it (which also
  # fails on the read-only Nix store). Strip the module so fzf-tab falls back to
  # its pure-zsh implementation, which works without the native accelerator.
  fzfTabNoModule = pkgs.runCommand "fzf-tab-no-module" { } ''
    cp -r ${pkgs.zsh-fzf-tab} $out
    chmod -R u+w $out
    rm -rf $out/share/fzf-tab/modules
  '';
in
{
  # Home Manager configuration
  home.username = username;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "24.05";

  # Let Home Manager manage itself
  programs.home-manager.enable = true;

  # ============================================================================
  # Packages (same for macOS and Linux, except GUI apps)
  # ============================================================================
  home.packages = with pkgs; [
    # Editor
    neovim
    opencode

    # Search & Navigation
    ripgrep      # Fast grep (rg)
    fd           # Fast find
    fzf          # Fuzzy finder
    eza          # Modern ls (icons, git status) - aliased to ls/ll/la/lt below
    tree         # Directory tree
    lsof         # List open files/ports

    # Git
    lazygit      # Git TUI
    git          # Git CLI
    gh           # GitHub CLI
    delta        # Better git diff
    neovim-remote # nvr - open files in parent nvim from lazygit

    # Language Support
    nodejs_22    # For LSP servers
    bun          # JS runtime / package manager (used for Codex install)
    python312    # For debugpy
    lua5_1       # For Neovim plugins
    cargo        # Rust package manager

    # Infrastructure as Code
    terraform

    # Kubernetes
    kubectl
    k9s

    # LSP Servers
    # Note: TypeScript 7 native LSP, basedpyright, and vscode-langservers-extracted
    # are installed via bun. See home.activation.bunGlobalPackages below.
    # (nodePackages was removed from nixpkgs)
    ruff         # Python LSP, linter, formatter
    lua-language-server
    postgres-language-server  # SQL LSP for Postgres (binary: postgrestools)

    # Linters & Formatters (conform.nvim + nvim-lint; deterministic via nix)
    stylua           # Lua formatter
    sqlfluff         # SQL lint + format (postgres dialect)
    hadolint         # Dockerfile linter
    shellcheck       # Shell linter
    yamllint         # YAML linter
    markdownlint-cli # Markdown linter (binary: markdownlint)

    # Build Tools
    gcc          # C compiler (treesitter parser compilation), includes g++
    gnumake
    # Note: tree-sitter-cli installed via bun (nixpkgs lags behind requirements)
    # See home.activation.bunGlobalPackages below
    pkg-config   # Find libraries during builds

    # Database
    postgresql   # PostgreSQL client (psql) and libpq
    libpq        # PostgreSQL C client library
    rainfrog     # PostgreSQL TUI (browse/run queries; <leader>D in nvim)

    # C/C++ Libraries for Python packages
    libffi       # Foreign function interface (required by cffi, etc.)

    # Cairo for SVG conversion
    cairo        # 2D graphics library
    pango        # Text rendering (often needed with cairo)

    # Terminal
    tmux
    starship

    # Docker CLI Tools
    lazydocker   # Docker TUI
    ctop         # Container metrics

    # Utilities
    openssh
    curl
    wget
    unzip
    jq           # JSON processor
    qrencode     # QR codes for pairing phones (t3-devpod pair)
    awscli2      # AWS CLI
    direnv       # Per-directory environment variables
    # OPA policy engine (opa). No prebuilt binary in the cache for
    # aarch64-darwin, so it builds from source; skip the giant Go test suite
    # (checkPhase) which otherwise stalls the install for many minutes.
    (open-policy-agent.overrideAttrs (_: { doCheck = false; }))
  ] ++ lib.optionals (!isDarwin) [
    chromium     # Native browser for Puppeteer in Linux containers
    glibcLocales # Locale data for containers (macOS has built-in locale support)
    bubblewrap   # Sandbox utility required by Codex on Linux
  ] ++ lib.optionals isDarwin [
    # macOS-only: GUI apps and tools that need OrbStack
    docker-client # Docker CLI (OrbStack provides daemon)
    devpod       # Dev environment manager (CLI)
    devpod-desktop # Dev environment manager (GUI)
  ];

  # ============================================================================
  # Zsh
  # ============================================================================
  programs.zsh = {
    enable = true;
    
    # Aliases
    shellAliases = {
      python = "python3";
      pip = "pip3";
      # eza (modern ls). --group-directories-first puts dirs on top; --git shows status.
      ls = "eza --icons=auto --group-directories-first";
      ll = "eza -l --icons=auto --git --group-directories-first";
      la = "eza -la --icons=auto --git --group-directories-first";
      lt = "eza --tree --level=2 --icons=auto --group-directories-first";
      ts = "tmux-sessionizer";
      lg = "lazygit";
      v = "nvim";
      cc = "claude --dangerously-skip-permissions";
      codex = "codex --dangerously-bypass-approvals-and-sandbox";
    };

    # Environment variables set in .zshenv
    sessionVariables = {
      PI_CONFIG_DIR = "dotfiles/omp";
      PI_CODING_AGENT_DIR = "${homeDirectory}/dotfiles/omp/agent";
      EDITOR = "nvim";
      COLORTERM = "truecolor";
      LANG = "en_US.UTF-8";
      LC_ALL = "en_US.UTF-8";
      # Help pip/Python find nix-installed libraries during compilation
      PKG_CONFIG_PATH = "$HOME/.nix-profile/lib/pkgconfig:$HOME/.nix-profile/share/pkgconfig";
      LIBRARY_PATH = "$HOME/.nix-profile/lib";
      C_INCLUDE_PATH = "$HOME/.nix-profile/include";
      CPLUS_INCLUDE_PATH = "$HOME/.nix-profile/include";
      OPENCODE_DISABLE_CLAUDE_CODE = "1";
      OPENCODE_DISABLE_CLAUDE_CODE_PROMPT = "1";
      OPENCODE_DISABLE_CLAUDE_CODE_SKILLS = "1";
      PI_OAUTH_CALLBACK_HOST = "0.0.0.0";
      PI_FORCE_IMAGE_PROTOCOL = "kitty";
    } // lib.optionalAttrs (!isDarwin) {
      PUPPETEER_EXECUTABLE_PATH = "$HOME/.nix-profile/bin/chromium";
    };

    # Environment setup in .zshenv (runs for all shells including non-interactive)
    envExtra = ''
      # Source Nix profile (supports both single-user and multi-user installations)
      # Unset guard variable so nix-daemon.sh re-adds nix to PATH for this shell.
      # The parent process (e.g. bash in devcontainers) may have already sourced it,
      # setting the guard, but zsh rebuilds PATH from scratch and needs it re-sourced.
      unset __ETC_PROFILE_NIX_SOURCED
      if [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then
        . "$HOME/.nix-profile/etc/profile.d/nix.sh"
      elif [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
        . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
      fi

      # Source home-manager session variables (PATH from sessionPath, etc.)
      # Unset guard so it re-runs — the parent process (e.g. bash in devcontainers)
      # may have already sourced it, but zsh needs the sessionPath entries re-added.
      unset __HM_SESS_VARS_SOURCED
      if [ -e "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" ]; then
        . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
      fi

      # Keep OMP paths available even when this shell inherits Home Manager's
      # zsh session guard from a parent shell. That guard can skip the generated
      # sessionVariables block after `exec zsh`, so export these load-bearing
      # variables outside the guard as well.
      export PI_CONFIG_DIR="dotfiles/omp"
      export PI_CODING_AGENT_DIR="$HOME/$PI_CONFIG_DIR/agent"
      export PI_FORCE_IMAGE_PROTOCOL="kitty"
      if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        export PUPPETEER_EXECUTABLE_PATH="$HOME/.nix-profile/bin/chromium"
      fi

      # Point glibc to Nix-provided locale data (Linux containers only)
      if [[ "$OSTYPE" == "linux-gnu"* ]] && [[ -e "$HOME/.nix-profile/lib/locale/locale-archive" ]]; then
        export LOCALE_ARCHIVE="$HOME/.nix-profile/lib/locale/locale-archive"
      fi
    '';

    # Add to PATH (runs in .zshrc for interactive shells)
    initContent = ''
      # Add dotfiles bin to PATH
      export PATH="$HOME/.dotfiles/bin:$PATH"
      
      # pipx path
      export PATH="$PATH:$HOME/.local/bin"
      
      # Bun
      export BUN_INSTALL="$HOME/.bun"
      export PATH="$BUN_INSTALL/bin:$PATH"
      [ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

      # npm global installs must not target the immutable Nix node prefix.
      export NPM_CONFIG_PREFIX="$HOME/.npm-global"
      export PATH="$NPM_CONFIG_PREFIX/bin:$PATH"
      
      # Google Chrome alias (macOS)
      if [[ "$OSTYPE" == "darwin"* ]]; then
        alias google-chrome="/Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome"
      fi

      # fzf-tab: replace zsh's completion menu with an fzf picker.
      # Make sure completion is initialised (compinit) before sourcing the plugin,
      # then load it. $realpath is provided by fzf-tab for previews.
      (( $+functions[compdef] )) || { autoload -Uz compinit && compinit }
      zstyle ':completion:*' menu no
      source ${fzfTabNoModule}/share/fzf-tab/fzf-tab.plugin.zsh
      zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'

      # T3 Code server on the tailnet for devpods; no-op on macOS or without tailscale.
      if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        ( ~/.dotfiles/bin/t3-devpod start >/dev/null 2>&1 & )
      fi

      # Auto-start tmux with default layout (skip if in IDE or already in tmux)
      if [[ "$TERM_PROGRAM" != "vscode" && -z "$INTELLIJ_ENVIRONMENT_READER" && -z "$VSCODE_PID" && -z "$VSCODE_INJECTION" ]]; then
        if command -v tmux &>/dev/null && [[ -z "$TMUX" ]]; then
          ~/.dotfiles/bin/tmux-startup
        fi
      fi
      
    '';

    # Completions
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    # History
    history = {
      size = 10000;
      save = 10000;
      ignoreDups = true;
      ignoreAllDups = true;
      ignoreSpace = true;
      share = true;
    };
  };

  # ============================================================================
  # Starship Prompt (minimal for mobile)
  # ============================================================================
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = false;
      format = "$directory$git_branch$character";
      right_format = "";
      
      directory = {
        truncation_length = 2;
        truncate_to_repo = true;
        style = "bold cyan";
      };
      
      git_branch = {
        format = "[$branch]($style) ";
        style = "bold purple";
      };
      
      character = {
        success_symbol = "[❯](green)";
        error_symbol = "[❯](red)";
      };
      
      # Disable verbose modules
      aws.disabled = true;
      nodejs.disabled = true;
      python.disabled = true;
      package.disabled = true;
      cmd_duration.disabled = true;
      username.disabled = true;
      hostname.disabled = true;
    };
  };

  # ============================================================================
  # tmux
  # ============================================================================
  programs.tmux = {
    enable = true;
    
    # Basic settings
    prefix = "C-a";
    keyMode = "vi";
    baseIndex = 1;
    escapeTime = 0;
    historyLimit = 50000;
    mouse = true;
    terminal = "tmux-256color";
    
    # Plugins
    plugins = with pkgs.tmuxPlugins; [
      {
        plugin = resurrect;
        extraConfig = ''
          # Save/restore sessions
          set -g @resurrect-capture-pane-contents 'on'
          set -g @resurrect-strategy-nvim 'session'
        '';
      }
      {
        plugin = continuum;
        extraConfig = ''
          # Auto-save every 15 minutes
          set -g @continuum-save-interval '15'
          # Auto-restore on tmux start
          set -g @continuum-restore 'on'
        '';
      }
      # Note: fzf-tmux-url plugin replaced by ~/.dotfiles/bin/tmux-url-picker
      # (bound to prefix+u in tmux.conf) to handle URLs that wrap across lines
    ];
    
    # Extra configuration (our full config)
    extraConfig = builtins.readFile ./tmux/tmux.conf;
  };

  # ============================================================================
  # Git
  # ============================================================================
  programs.git = {
    enable = true;
    
    settings = {
      user.name = "Coulton Fraser";
      user.email = "22457956+CoultonF@users.noreply.github.com";
      # Push over HTTPS with the gh login (what `gh auth setup-git` would write,
      # which can't write here because this file is read-only)
      credential."https://github.com".helper = "!${pkgs.gh}/bin/gh auth git-credential";
      init.defaultBranch = "main";
      pull.rebase = false;
      push.autoSetupRemote = true;
      merge.conflictstyle = "diff3";
      diff.colorMoved = "default";
    };
  };

  # Delta for better diffs
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      light = false;
      side-by-side = true;
      line-numbers = true;
    };
  };

  # ============================================================================
  # FZF
  # ============================================================================
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultOptions = [
      "--height=50%"
      "--layout=reverse"
      "--border"
    ];
  };

  # ============================================================================
  # Direnv
  # ============================================================================
  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;  # Better nix integration
  };

  # ============================================================================
  # Modern CLI tools
  # ============================================================================

  # bat - syntax-highlighted cat/pager (acts like cat when piped)
  programs.bat.enable = true;

  # btop - resource monitor. The TTY theme draws with the terminal's own ANSI
  # palette, so it follows Ghostty's Catppuccin Latte/Mocha light/dark switch.
  programs.btop = {
    enable = true;
    settings = {
      color_theme = "TTY";
      theme_background = false;
      vim_keys = true;
    };
  };

  # zoxide - frecency-based directory jumping (`z <dir>`, `zi` for interactive)
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  # atuin - SQLite-backed, searchable shell history. Ctrl-R opens the picker;
  # Up-arrow is left as the normal line-history binding. Local-only by default
  # (no account/sync required).
  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    flags = [ "--disable-up-arrow" ];
    settings = {
      auto_sync = false;
      update_check = false;
      style = "compact";
    };
  };

  # ============================================================================
  # Config Files
  # ============================================================================
  
  # Neovim config (link entire directory)
  xdg.configFile."nvim" = {
    source = ./nvim;
    recursive = true;
  };


  # Ghostty config
  xdg.configFile."ghostty/config".source = ./ghostty/config;

  # Lazygit config
  xdg.configFile."lazygit/config.yml".source = ./lazygit/config.yml;

  xdg.configFile."k9s/views.yaml".text = ''
    views:
      v1/nodes:
        columns:
          - NAME
          - 'INSTANCE-TYPE:.metadata.labels.node\.kubernetes\.io/instance-type'
          - 'POOL:.metadata.labels.rcom\.io/pool'
          - 'COLOUR:.metadata.labels.rcom\.io/slot'
          - 'AZ:.metadata.labels.topology\.kubernetes\.io/zone'
          - STATUS
          - ROLE
          - AGE
  '';

  # Linux workstation only. The timer never starts a VM or logs in to SSO.
  home.file.".local/bin/rcom-devvm" = lib.mkIf (!isDarwin) {
    source = ./bin/rcom-devvm;
  };
  systemd.user.services.rcom-devvm-credentials = lib.mkIf (!isDarwin) {
    Unit.Description = "Refresh development AWS credentials in running RCOM VMs";
    Service = {
      Type = "oneshot";
      Environment = "PATH=%h/.local/bin:%h/.nix-profile/bin:/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin";
      EnvironmentFile = "-%E/rcom-devvm/host.env";
      ExecCondition = "${pkgs.bash}/bin/bash -c 'command -v devvm >/dev/null'";
      ExecStart = "${pkgs.bash}/bin/bash ${./bin/rcom-devvm} creds";
    };
  };
  systemd.user.timers.rcom-devvm-credentials = lib.mkIf (!isDarwin) {
    Unit.Description = "Keep running RCOM devvm AWS sessions current";
    Timer = {
      OnStartupSec = "2min";
      OnUnitActiveSec = "5min";
    };
    Install.WantedBy = [ "timers.target" ];
  };

  # A workstation's T3 server runs as t3code.service, a unit T3 writes itself, so add
  # to it with a drop-in. Agents inherit the server's environment, so load the same
  # keys.env that t3-devpod loads in a devpod (POSTHOG_PERSONAL_API_KEY for MCP).
  xdg.configFile."systemd/user/t3code.service.d/keys.conf" = lib.mkIf (!isDarwin) {
    text = ''
      [Service]
      EnvironmentFile=-%h/.t3/keys.env
    '';
  };

  # Oracle config
  home.file.".oracle/config.json".source = ./oracle/config.json;


  # Shared Agent Skills for OMP and Zed
  # Keep this out of the Nix store so skill edits apply immediately.
  home.file.".agents/skills".source =
    config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/.dotfiles/agent-skills";

  # Claude Code and the Antigravity CLI (agy) get the same skills, one link per
  # skill so claude.ai's synced/ directory in ~/.claude/skills and any skills agy
  # creates in ~/.gemini/config/skills stay untouched.
  imports = [
    {
      home.file = lib.concatMapAttrs
        (name: _:
          lib.genAttrs [ ".claude/skills/${name}" ".gemini/config/skills/${name}" ] (_: {
            source = config.lib.file.mkOutOfStoreSymlink
              "${homeDirectory}/.dotfiles/agent-skills/${name}";
          }))
        (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./agent-skills));
    }
  ];


  # Keep npm global installs out of the immutable Nix store.
  home.file.".npmrc".text = ''
    prefix=${homeDirectory}/.npm-global
  '';

  # ============================================================================
  # Environment
  # ============================================================================
  # Note: tmux-sessionizer is already in ~/.dotfiles/bin/ which is added to PATH
  home.sessionPath = [
    "$HOME/.bun/bin"
    "$HOME/.npm-global/bin"
    "$HOME/.dotfiles/bin"
    "$HOME/.local/bin"
  ];

  # ============================================================================
  # bun global packages (for npm registry CLIs where nixpkgs lags behind)
  # ============================================================================
  home.activation.bunGlobalPackages = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    export BUN_INSTALL="${homeDirectory}/.bun"
    export PATH="${homeDirectory}/.bun/bin:${bunPinned}/bin:${pkgs.nodejs_22}/bin:${pkgs.unzip}/bin:$PATH"
    mkdir -p "${homeDirectory}/.bun/bin"

    bun_bin="${homeDirectory}/.bun/bin/bun"

    # Trust Nix for the native arch, never uname: under OrbStack this amd64-
    # personality container reports uname -m=x86_64 even though the real VM is
    # arm64. Nix evaluates this module as its true host system, so branch on it.
    nix_system="${pkgs.stdenv.hostPlatform.system}"

    if [ "$nix_system" = "aarch64-linux" ]; then
      # Native arm64: point bun at the Nix-built, loader-patched binary
      # (bunPinned, >=1.4.4). A curl-installed or raw-prebuilt arm64 bun cannot
      # run here -- the amd64 base image has no /lib/ld-linux-aarch64.so.1; only
      # Nix's autoPatchelf'd binary resolves its interpreter. Running the x64
      # build under emulation instead is what wedged OMP's event loop. arm64 has
      # no AVX2 concept, so the x64 baseline/modern handling is skipped entirely.
      ln -sfn "${bunPinned}/bin/bun" "$bun_bin"
    else
      # x86_64 (e.g. AWS EC2 amd64 devpods, which have AVX2). Bun's default x64
      # build requires AVX2; on CPUs without it bun warns "CPU lacks AVX support"
      # and crashes intermittently. The official installer is idempotent *by
      # version*, so it will NOT swap a same-version default build for the
      # baseline variant -- fetch the baseline zip directly.
      install_bun_baseline() {
        tag="$(${pkgs.curl}/bin/curl -fsSLI -o /dev/null -w '%{url_effective}' \
              https://github.com/oven-sh/bun/releases/latest 2>/dev/null | sed 's#.*/tag/##')"
        [ -n "$tag" ] || tag="bun-v$("$bun_bin" --version 2>/dev/null || echo "")"
        [ "$tag" = "bun-v" ] && return 1
        tmp="$(mktemp -d)"
        if ${pkgs.curl}/bin/curl -fsSL \
             "https://github.com/oven-sh/bun/releases/download/$tag/bun-linux-x64-baseline.zip" \
             -o "$tmp/bun.zip" \
           && ${pkgs.unzip}/bin/unzip -oq "$tmp/bun.zip" -d "$tmp"; then
          mkdir -p "$(dirname "$bun_bin")"
          install -m755 "$tmp/bun-linux-x64-baseline/bun" "$bun_bin"
        fi
        rm -rf "$tmp"
      }

      bun_arch=""
      if [ -x "$bun_bin" ]; then
        bun_arch="$("$bun_bin" -e 'process.stdout.write(process.platform + "-" + process.arch)' 2>/dev/null || true)"
      fi

      if [ ! -x "$bun_bin" ]; then
        ${pkgs.curl}/bin/curl -fsSL https://bun.com/install | ${pkgs.bash}/bin/bash || true
      elif [ "$bun_arch" = "linux-x64" ] && ! grep -qi avx2 /proc/cpuinfo; then
        # No AVX2: must use the baseline build. Reinstall only when the current
        # build is wrong (it warns "lacks AVX"). Never run "bun upgrade" here --
        # it can reintroduce a default build that crashes on this CPU.
        if "$bun_bin" --revision 2>&1 | grep -qi "lacks AVX"; then
          echo "Installing Bun x64-baseline build for CPU without AVX2..."
          install_bun_baseline || true
        fi
      else
        "$bun_bin" upgrade || true
      fi
    fi

    set_omp_native_target() {
      omp_native_platform=""
      if [ -x "$bun_bin" ]; then
        omp_native_platform="$("$bun_bin" -e 'process.stdout.write(process.platform + "-" + process.arch)' 2>/dev/null || true)"
      fi
      case "$omp_native_platform" in
        linux-x64 | darwin-x64 | linux-arm64 | darwin-arm64)
          ;;
        *)
          # Fallback when bun can't self-report: trust Nix's system, not uname
          # (which lies under OrbStack's amd64 personality).
          case "$nix_system" in
            aarch64-linux) omp_native_platform="linux-arm64" ;;
            x86_64-linux)  omp_native_platform="linux-x64" ;;
            *)
              case "$(uname -s):$(uname -m)" in
                Linux:x86_64)  omp_native_platform="linux-x64" ;;
                Linux:aarch64) omp_native_platform="linux-arm64" ;;
                Darwin:x86_64) omp_native_platform="darwin-x64" ;;
                Darwin:arm64)  omp_native_platform="darwin-arm64" ;;
                *) return 1 ;;
              esac
              ;;
          esac
          ;;
      esac

      # arm64 ships a single addon variant (no AVX2 tiers); the loader probes the
      # bare "pi_natives.<platform>.node" name -- no -baseline/-modern suffix.
      case "$omp_native_platform" in
        linux-arm64 | darwin-arm64)
          omp_native_file="pi_natives.$omp_native_platform.node"
          return 0
          ;;
      esac

      if [ "''${PI_NATIVE_VARIANT:-}" = "modern" ] || [ "''${PI_NATIVE_VARIANT:-}" = "baseline" ]; then
        omp_native_variant="$PI_NATIVE_VARIANT"
      elif [ "$omp_native_platform" = "linux-x64" ]; then
        if grep -qi avx2 /proc/cpuinfo 2>/dev/null; then
          omp_native_variant="modern"
        else
          omp_native_variant="baseline"
        fi
      elif { sysctl -n machdep.cpu.leaf7_features 2>/dev/null | grep -qi avx2; } || { sysctl -n machdep.cpu.features 2>/dev/null | grep -qi avx2; }; then
        omp_native_variant="modern"
      else
        omp_native_variant="baseline"
      fi

      omp_native_file="pi_natives.$omp_native_platform-$omp_native_variant.node"
    }

    ensure_omp_native_staged() {
      set_omp_native_target || return 0
      native_dir="${homeDirectory}/.bun/install/global/node_modules/@oh-my-pi/pi-natives/native"
      leaf_dir="${homeDirectory}/.bun/install/global/node_modules/@oh-my-pi/pi-natives-$omp_native_platform"
      native_path="$native_dir/$omp_native_file"
      leaf_path="$leaf_dir/$omp_native_file"

      # The loader probes @oh-my-pi/pi-natives/native, not the platform leaf package.
      # Treat the leaf package as a staging source only.

      if [ -f "$native_path" ]; then
        return 0
      fi

      if [ ! -f "$leaf_path" ]; then
        return 1
      fi

      mkdir -p "$native_dir" && rm -f "$native_path" && cp -f "$leaf_path" "$native_path"
    }

    # `bun add -g` only replaces a bin that already links to its own
    # ../install/global/node_modules path. Anything else left in ~/.bun/bin (a
    # dangling link, or one from another install) fails with "EEXIST".
    clear_foreign_bun_bin() {
      link="${homeDirectory}/.bun/bin/$1"
      [ -e "$link" ] || [ -L "$link" ] || return 0
      case "$(readlink "$link" 2>/dev/null)" in
        ../install/global/node_modules/*) return 0 ;;
      esac
      rm -f "$link"
    }

    install_omp_with_native() {
      set_omp_native_target || return 0
      echo "Installing OMP native addon for $omp_native_platform..."
      clear_foreign_bun_bin omp
      if "${homeDirectory}/.bun/bin/bun" add -g "$1" @oh-my-pi/pi-natives "@oh-my-pi/pi-natives-$omp_native_platform"; then
        ensure_omp_native_staged || echo "WARNING: Failed to stage OMP native addon"
      else
        echo "WARNING: Failed to install OMP native addon"
      fi
    }

    install_bun_global() {
      pkg="$1"
      bin="$2"
      if [ "$bin" = "omp" ] && set_omp_native_target; then
        install_omp_with_native "$pkg"
      elif [ ! -x "${homeDirectory}/.bun/bin/$bin" ]; then
        echo "Installing $pkg via bun..."
        clear_foreign_bun_bin "$bin"
        "${homeDirectory}/.bun/bin/bun" add -g "$pkg" || echo "WARNING: Failed to install $pkg"
      fi
    }

    ensure_typescript7() {
      tsc="${homeDirectory}/.bun/bin/tsc"
      version=""
      if [ -x "$tsc" ]; then
        version="$("$tsc" --version 2>/dev/null || true)"
      fi
      case "$version" in
        "Version 7."*) return 0 ;;
      esac
      echo "Installing typescript@^7 via bun..."
      clear_foreign_bun_bin tsc
      "${homeDirectory}/.bun/bin/bun" add -g "typescript@^7" || echo "WARNING: Failed to install typescript@^7"
    }


    if [ -x "$bun_bin" ]; then
      install_bun_global tree-sitter-cli tree-sitter
      install_bun_global basedpyright basedpyright-langserver
      ensure_typescript7
      install_bun_global vscode-langservers-extracted vscode-json-language-server
      install_bun_global @steipete/oracle oracle
      # A standalone Codex in ~/.local/bin (Codex's own installer puts one there)
      # shadows bun's on PATHs that list ~/.local/bin first, as T3 and bash do, and
      # ships without the codex-code-mode-host beside it, so Codex fails with "code
      # mode host missing". bun's package carries the host; drop the stray binary.
      stray_codex="${homeDirectory}/.local/bin/codex"
      if [ -f "$stray_codex" ] && [ ! -L "$stray_codex" ] && [ ! -e "${homeDirectory}/.local/bin/codex-code-mode-host" ]; then
        echo "Removing standalone Codex at $stray_codex; bun's Codex replaces it"
        rm -f "$stray_codex"
      fi
      install_bun_global @openai/codex codex
      install_bun_global @earendil-works/pi-coding-agent pi
      install_bun_global @oh-my-pi/pi-coding-agent omp
      install_bun_global @termdraw/app termdraw
      install_bun_global oxlint oxlint
      install_bun_global oxfmt oxfmt
      ${if isDarwin then ''
      install_bun_global t3 t3
      '' else ''
      # T3 Code on Linux comes from IJACK's private fork (ijack-technologies/t3code);
      # npm's `t3` lacks the fork's changes, Tailscale sign-in among them. Each
      # release ships a self-contained t3-<version>-linux-<arch>.tar.gz, fetched
      # with gh's login and checked against the release's SHA256SUMS. Keep npm's t3
      # when gh can't reach the fork or the build won't run here (an arm64 Nix
      # system in an amd64 image has no arm64 loader). The fork builds no macOS CLI,
      # so macOS keeps npm's.
      t3_repo=ijack-technologies/t3code
      t3_root="${homeDirectory}/.local/share/t3-fork"
      t3_link="${homeDirectory}/.bun/bin/t3"
      case "$nix_system" in
        x86_64-linux) t3_arch=x64 ;;
        aarch64-linux) t3_arch=arm64 ;;
        *) t3_arch="" ;;
      esac
      t3_tag="$(${pkgs.gh}/bin/gh release view -R "$t3_repo" --json tagName -q .tagName 2>/dev/null || true)"
      t3_name="t3-''${t3_tag#v}-linux-$t3_arch"
      t3_tmp=""
      use_fork_t3() {
        "$t3_root/$t3_name/t3" --version >/dev/null 2>&1 || return 1
        if [ -d "${homeDirectory}/.bun/install/global/node_modules/t3" ]; then
          "$bun_bin" remove -g t3 >/dev/null 2>&1 || true
        fi
        ln -sfn "$t3_root/$t3_name/t3" "$t3_link"
      }
      if [ -n "$t3_tag" ] && [ -n "$t3_arch" ] && [ -x "$t3_root/$t3_name/t3" ] && use_fork_t3; then
        :
      elif [ -n "$t3_tag" ] && [ -n "$t3_arch" ] \
        && t3_tmp="$(mktemp -d)" \
        && ${pkgs.gh}/bin/gh release download "$t3_tag" -R "$t3_repo" -D "$t3_tmp" -p "$t3_name.tar.gz" -p SHA256SUMS \
        && (cd "$t3_tmp" && grep " $t3_name.tar.gz\$" SHA256SUMS | sha256sum -c --quiet -) \
        && mkdir -p "$t3_root" \
        && ${pkgs.gzip}/bin/gzip -dc "$t3_tmp/$t3_name.tar.gz" | ${pkgs.gnutar}/bin/tar -x -C "$t3_root" \
        && use_fork_t3; then
        echo "Installed t3 $t3_tag from IJACK's T3 Code fork"
      else
        echo "WARNING: could not install t3 from $t3_repo; using npm's t3"
        clear_foreign_bun_bin t3
        install_bun_global t3 t3
      fi
      [ -z "$t3_tmp" ] || rm -rf "$t3_tmp"
      ''}
    else
      echo "WARNING: $bun_bin not found; skipping bun-managed global CLIs"
    fi
  '';

  # Use Anthropic's native Claude Code so it can update independently of nixpkgs.
  home.activation.claudeCli = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -x "${homeDirectory}/.local/bin/claude" ]; then
      echo "Installing Claude Code..."
      (
        set -o pipefail
        $DRY_RUN_CMD ${pkgs.curl}/bin/curl -fsSL https://claude.ai/install.sh |
          $DRY_RUN_CMD ${pkgs.bash}/bin/bash
      ) || echo "WARNING: Failed to install Claude Code"
    fi
  '';

  # Antigravity CLI (agy): Google ships it only as a native binary through its
  # installer, which puts it in ~/.local/bin and exits when it's already there;
  # agy then updates itself. The installer ends by running `agy install`, which
  # appends PATH lines to shell profiles. Home Manager owns those and already
  # puts ~/.local/bin on PATH, so pass --skip-path --skip-aliases to that step.
  home.activation.antigravityCli = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -x "${homeDirectory}/.local/bin/agy" ]; then
      echo "Installing Antigravity CLI (agy)..."
      agy_tmp="$(mktemp -d)"
      if ${pkgs.curl}/bin/curl -fsSL https://antigravity.google/cli/install.sh -o "$agy_tmp/install.sh"; then
        ${pkgs.gnused}/bin/sed -i 's/"$BINARY_PATH" install /"$BINARY_PATH" install --skip-path --skip-aliases /' "$agy_tmp/install.sh"
        PATH="${lib.makeBinPath [ pkgs.curl pkgs.coreutils pkgs.gnused pkgs.gnugrep pkgs.gnutar pkgs.gzip ]}:$PATH" \
          ${pkgs.bash}/bin/bash "$agy_tmp/install.sh" || echo "WARNING: Failed to install Antigravity CLI"
      else
        echo "WARNING: Could not download the Antigravity CLI installer"
      fi
      rm -rf "$agy_tmp"
    fi
  '';

  # Merge permission defaults into the writable user config, not a store symlink.
  home.activation.codexSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.python312}/bin/python3 ${./codex/setup-config.py}
  '';

  # Seed the T3 Code desktop app's providers. Devpods do
  # this in `t3-devpod start` instead, since their T3 home is on /workspace.
  home.activation.t3Defaults = lib.mkIf isDarwin (lib.hm.dag.entryAfter [ "claudeCli" "antigravityCli" ] ''
    PATH="${pkgs.jq}/bin:$PATH" $DRY_RUN_CMD ${pkgs.bash}/bin/bash ${./bin/t3-defaults} || echo "WARNING: t3-defaults failed"
  '');

  # ============================================================================
  # Note: OrbStack is used for Docker on macOS (installed separately)
  # OrbStack handles its own startup and doesn't need a launchd agent
  # ============================================================================
}
