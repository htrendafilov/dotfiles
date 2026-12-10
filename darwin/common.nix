{ pkgs, user, hostname, self, ... }:
{
  # Determinate Nix manages the Nix daemon itself, so nix-darwin must not.
  nix.enable = false;
  nixpkgs.config.allowUnfree = true;

  networking.hostName = hostname;
  networking.localHostName = hostname;
  networking.computerName = hostname;

  system.primaryUser = user;
  users.users.${user}.home = "/Users/${user}";
  system.configurationRevision = self.rev or self.dirtyRev or null;
  system.stateVersion = 6;

  programs.zsh.enable = true;
  # Do not run compinit in /etc/zshrc: home-manager runs it once in ~/.zshrc.
  # (Keep programs.zsh.enableCompletion at its default true, otherwise
  # nix-darwin drops nix-zsh-completions from the system profile.)
  programs.zsh.enableGlobalCompInit = false;

  # ---- Always-on server behaviour ----
  power.sleep.computer = "never";
  power.sleep.display = 15;
  power.sleep.harddisk = "never";
  power.restartAfterPowerFailure = true;

  # ---- Remote access ----
  # Open-source tailscaled as a system daemon: starts at boot, before login,
  # and supports Tailscale SSH (the App Store / standalone apps do not).
  services.tailscale.enable = true;

  # ---- macOS defaults ----
  system.defaults = {
    dock.autohide = false;
    dock.show-recents = false;
    dock.mru-spaces = false;
    finder.AppleShowAllExtensions = true;
    finder.ShowPathbar = true;
    finder.FXPreferredViewStyle = "Nlsv";
    NSGlobalDomain.AppleShowAllExtensions = true;
    NSGlobalDomain.KeyRepeat = 2;
    NSGlobalDomain.InitialKeyRepeat = 15;
    screencapture.location = "~/Pictures/Screenshots";
  };

  # ---- GUI apps via Homebrew (managed declaratively) ----
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      # Switch to "zap" once everything you use is listed here:
      # it removes anything Homebrew installed that is not in this file.
      cleanup = "none";
    };
    # oMLX is not in homebrew-core: third-party tap with a custom clone URL.
    taps = [
      { name = "jundot/omlx"; clone_target = "https://github.com/jundot/omlx"; }
      # omp (omp.sh) ships its Homebrew formula from its own tap.
      { name = "can1357/tap"; clone_target = "https://github.com/can1357/homebrew-tap"; }
    ];
    brews = [
      # Local LLM server (OpenAI API + chat UI) for Apple Silicon.
      # --with-grammar adds xgrammar, which Qwen4's tokenizer code imports.
      { name = "jundot/omlx/omlx"; args = [ "with-grammar" ]; }
      # Coding agent (opencode.ai). Updates often, so Homebrew rather than nixpkgs.
      "opencode"
      # herdr: agent multiplexer that lives in your terminal (herdr.dev)
      "herdr"
      # omp (omp.sh, oh-my-pi): terminal coding agent. Updates often.
      "can1357/tap/omp"
      # agent-browser (Vercel): browser automation CLI for AI agents.
      # After install run `agent-browser install` once (downloads Chrome for Testing).
      "agent-browser"
    ];
    casks = [
      "orbstack"     # Docker + lightweight Linux machines
      "utm"          # full Linux VM
      "wezterm"
      "lm-studio"    # local LLMs
      "claude-code"  # Claude Code CLI (Anthropic)
      "codex"        # OpenAI Codex CLI
      "grok-build"   # Grok Build CLI (xAI): grok, agent, agent-host
      "antigravity-cli"  # Google Antigravity CLI: agy (auto-update disabled; use brew upgrade)
    ];
    masApps = { };
  };

  # ---- Local LLM server: oMLX (installed via Homebrew above) ----
  # System LaunchDaemon that runs as the user, so it starts at boot even
  # without a GUI login (the mini is headless/always-on). Localhost only;
  # reach it remotely with `ssh -L 8000:127.0.0.1:8000 mini`.
  # Models live in ~/.omlx/models, per-model settings in ~/.omlx/model_settings.json.
  launchd.daemons.omlx.serviceConfig = {
    Label = "org.nixos.omlx";
    ProgramArguments = [
      "/opt/homebrew/bin/omlx" "serve"
      "--host" "127.0.0.1" "--port" "8000"
      "--model-dir" "/Users/${user}/.omlx/models"
    ];
    UserName = user;
    WorkingDirectory = "/Users/${user}";
    EnvironmentVariables = {
      HOME = "/Users/${user}";
      PATH = "/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin";
    };
    RunAtLoad = true;
    KeepAlive = true;
    StandardOutPath = "/Users/${user}/.omlx/logs/launchd.out.log";
    StandardErrorPath = "/Users/${user}/.omlx/logs/launchd.err.log";
  };
}
