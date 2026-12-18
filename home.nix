# /etc/nixos/home.nix
{ config, lib, pkgs, inputs, ... }:

let
  graphify = pkgs.python3Packages.buildPythonApplication {
    pname = "graphifyy"; # PyPI name; binary is still `graphify`
    version = (builtins.fromTOML (builtins.readFile "${inputs.graphify-src}/pyproject.toml")).project.version;
    pyproject = true;

    src = inputs.graphify-src;

    build-system = with pkgs.python3Packages; [
      setuptools
      wheel
    ];

    dependencies = with pkgs.python3Packages; [
      networkx
      numpy
      rapidfuzz
      pyyaml
      tree-sitter
      tree-sitter-python
      tree-sitter-javascript
      tree-sitter-typescript
      tree-sitter-rust
      tree-sitter-c-sharp
      tree-sitter-bash
      tree-sitter-json
      # `mcp` extra, needed for `graphify mcp`
      mcp
      starlette
      anyio
    ] ++ (with pkgs.python3Packages.tree-sitter-grammars; [
      tree-sitter-go
      tree-sitter-java
      tree-sitter-groovy
      tree-sitter-c
      tree-sitter-cpp
      tree-sitter-ruby
      tree-sitter-kotlin
      tree-sitter-scala
      tree-sitter-php
      tree-sitter-swift
      tree-sitter-lua
      tree-sitter-zig
      tree-sitter-powershell
      tree-sitter-elixir
      tree-sitter-objc
      tree-sitter-julia
      tree-sitter-verilog
      tree-sitter-fortran
    ]);

    # nixpkgs grammar versions don't all match upstream's pins (kotlin, fortran, groovy)
    pythonRelaxDeps = true;

    doCheck = false; # Skip test suite during build
  };

  omniroute = pkgs.writeShellScriptBin "omniroute" ''
    exec ${pkgs.nodejs_22}/bin/npx -y omniroute@latest "$@"
  '';

  rust-asc = pkgs.rustPlatform.buildRustPackage {
    pname = "rust_ASC";
    version = "unstable";
    src = inputs.rust-asc-src;
    cargoHash = "sha256-RxmdV70RwAACklRi7H7iOHHSblprAu/XQxpAJXvanCY=";
  };

  rust-anything = pkgs.rustPlatform.buildRustPackage {
    pname = "rust-anything";
    version = (builtins.fromTOML (builtins.readFile "${inputs.rust-anything-src}/Cargo.toml")).package.version;
    src = inputs.rust-anything-src;
    cargoHash = "sha256-78K0rTwmJB6XaZznsANPohY78rcEVReoirYZREo1RsA=";
    # Unit/integration tests spawn `cargo fmt` and external subprocesses unavailable in sandbox.
    doCheck = false;
  };

  agy-fast = pkgs.stdenvNoCC.mkDerivation {
    pname = "agy-fast";
    version = (builtins.fromJSON (builtins.readFile "${inputs.agy-fast-src}/package.json")).version;
    src = inputs.agy-fast-src;
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/lib/agy-fast $out/bin
      cp -r package.json plugin.json mcp_config.json hooks.json rules assets dist scripts $out/lib/agy-fast/
      cat > $out/bin/agy-fast <<EOF
      #!${pkgs.runtimeShell}
      exec ${pkgs.nodejs_22}/bin/node $out/lib/agy-fast/scripts/install.mjs "\$@"
      EOF
      cat > $out/bin/agy-fast-mcp <<EOF
      #!${pkgs.runtimeShell}
      exec ${pkgs.nodejs_22}/bin/node $out/lib/agy-fast/dist/mcp-server.mjs "\$@"
      EOF
      chmod +x $out/bin/agy-fast $out/bin/agy-fast-mcp
    '';
  };

  # Dynamically map all skills from addyosmani/agent-skills
  agentSkillNames = builtins.attrNames (builtins.readDir "${inputs.agent-skills-src}/skills");

  claudeSkills = builtins.listToAttrs (map (name: {
    name = ".claude/skills/${name}";
    value = { source = "${inputs.agent-skills-src}/skills/${name}"; };
  }) agentSkillNames);

  genericSkills = builtins.listToAttrs (map (name: {
    name = ".agents/skills/${name}";
    value = { source = "${inputs.agent-skills-src}/skills/${name}"; };
  }) agentSkillNames);

  # Map every <src>/<dir>/<name> to both ~/.claude/skills and ~/.agents/skills
  skillsFrom = dir: builtins.listToAttrs (builtins.concatMap (name: [
    { name = ".claude/skills/${name}"; value.source = "${dir}/${name}"; }
    { name = ".agents/skills/${name}"; value.source = "${dir}/${name}"; }
  ]) (builtins.attrNames (builtins.readDir dir)));

  # Map every *.md in a dir to ~/.claude/<target>/<file>
  mdFilesFrom = dir: target: builtins.listToAttrs (map (f: {
    name = ".claude/${target}/${f}";
    value.source = "${dir}/${f}";
  }) (builtins.filter (f: lib.hasSuffix ".md" f)
    (builtins.attrNames (builtins.readDir dir))));

  # AgriciDaniel/claude-obsidian: skills/* + subagents (plugin hooks skipped:
  # they need CLAUDE_PLUGIN_ROOT, only set when installed as a plugin)
  claudeObsidian = skillsFrom "${inputs.claude-obsidian-src}/skills"
    // mdFilesFrom "${inputs.claude-obsidian-src}/agents" "agents";

  # eugeniughelbur/obsidian-second-brain: repo root is the skill (SKILL.md,
  # references/, scripts/); commands/*.md are Claude Code slash commands
  obsidianSecondBrain = {
    ".claude/skills/obsidian-second-brain".source = inputs.obsidian-second-brain-src;
    ".agents/skills/obsidian-second-brain".source = inputs.obsidian-second-brain-src;
  } // mdFilesFrom "${inputs.obsidian-second-brain-src}/commands" "commands";

  # emilkowalski/skills & vercel-labs/skills
  emilSkills = skillsFrom "${inputs.emil-skills-src}/skills";
  vercelSkills = skillsFrom "${inputs.vercel-skills-src}/skills";

  # SimoneAvogadro/android-reverse-engineering-skill
  androidReSkills = skillsFrom "${inputs.android-re-skill-src}/plugins/android-reverse-engineering/skills";

  # janestreet/agent_skills (top-level dirs containing SKILL.md)
  janestreetSkills = builtins.listToAttrs (builtins.concatMap (name: [
    { name = ".claude/skills/${name}"; value.source = "${inputs.janestreet-skills-src}/${name}"; }
    { name = ".agents/skills/${name}"; value.source = "${inputs.janestreet-skills-src}/${name}"; }
  ]) (builtins.filter (name:
    builtins.pathExists "${inputs.janestreet-skills-src}/${name}/SKILL.md"
  ) (builtins.attrNames (builtins.readDir inputs.janestreet-skills-src))));

  # Video / motion skills: one skill dir -> ~/.claude/skills and ~/.agents/skills
  # (agy gets them through home.activation.agySkills, which mirrors ~/.claude/skills)
  bothSkill = name: path: {
    ".claude/skills/${name}".source = path;
    ".agents/skills/${name}".source = path;
  };

  # kajisho5/ffmpeg-skill: the repo root is the skill (SKILL.md + scripts/ run with
  # python3 + ffmpeg from configuration.nix). Copy only what the skill reads; the repo
  # is 137 MB and agy would duplicate it. The MCP server is optional and not wired.
  ffmpegSkill = pkgs.runCommand "ffmpeg-skill" { } ''
    mkdir -p $out
    cp -r ${inputs.ffmpeg-skill-src}/{SKILL.md,LICENSE,scripts,references,templates,docs} $out/
    chmod -R u+w $out
    rm -rf $out/docs/demos
  '';

  videoSkills =
    bothSkill "hyperframes-registry" "${inputs.hyperframes-src}/skills/hyperframes-registry"
    // bothSkill "gsap-core" "${inputs.gsap-skills-src}/skills/gsap-core"
    // bothSkill "gsap-plugins" "${inputs.gsap-skills-src}/skills/gsap-plugins"
    // bothSkill "remotion-maps" "${inputs.remotion-skills-src}/skills/remotion-maps"
    // bothSkill "ffmpeg-skill" ffmpegSkill
    // {
      # impeccable ships a different build per agent
      ".claude/skills/impeccable".source = "${inputs.impeccable-src}/.claude/skills/impeccable";
      ".agents/skills/impeccable".source = "${inputs.impeccable-src}/.agents/skills/impeccable";
    };

  # Shared MCP servers for Claude Code and agy
  mcpConfig = {
    mcpServers = {
      rea = {
        command = "${inputs.rea-flake.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/rea";
        args = [ "mcp" ];
      };
      graphify = {
        # MCP stdio server is `python -m graphify.serve [graph.json]` (default: ./graphify-out/graph.json)
        command = "${pkgs.python3.withPackages (_: [ (pkgs.python3Packages.toPythonModule graphify) ])}/bin/python";
        args = [ "-m" "graphify.serve" ];
      };
      asc = {
        command = "${rust-asc}/bin/rust_ASC";
        args = [ "mcp" ];
      };
      fast = {
        command = "${agy-fast}/bin/agy-fast-mcp";
      };
      rust-anything = {
        command = "${rust-anything}/bin/rust-anything";
        args = [ "mcp" ];
      };
    };
  };
in
{
  imports = [
    inputs.spicetify-nix.homeManagerModules.default
  ];
  programs.spicetify =
    let
      spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      enable = true;
      enabledExtensions = with spicePkgs.extensions; [
        adblockify
        hidePodcasts
        shuffle
      ];
      theme = spicePkgs.themes.catppuccin;
      colorScheme = "mocha";
    };
  
  home.stateVersion = "26.05";
  programs.home-manager.enable = true;

  # Make 'graphify' available in your terminal $PATH
  home.packages = [
    graphify
    omniroute
    rust-asc
    rust-anything
    agy-fast
    inputs.thorn.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop
    inputs.spotifast.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # OmniRoute autostart (NixOS-safe replacement for `omniroute autostart enable`,
  # which would hardcode GC-able /nix/store and npx-cache paths into the unit).
  systemd.user.services.omniroute = {
    Unit = {
      Description = "OmniRoute AI proxy router";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
    };
    Service = {
      ExecStart = "${omniroute}/bin/omniroute serve --no-open";
      Environment = [ "PATH=${pkgs.nodejs_22}/bin:/run/current-system/sw/bin" ];
      EnvironmentFile = "-%h/.omniroute/.env";
      Restart = "on-failure";
      RestartSec = 10;
    };
    Install.WantedBy = [ "default.target" ];
  };

  # agy (Antigravity CLI) skills: mirror everything Claude Code has in
  # ~/.claude/skills (flake-managed + manually installed) into agy's global
  # skills dir. agy skips symlinked skills and /nix/store paths, so these must
  # be real copies; a manifest tracks what we own so agy-only skills survive.
  home.activation.agySkills = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [[ -z "''${DRY_RUN:-}" ]]; then
      src="$HOME/.claude/skills"
      dst="$HOME/.gemini/config/skills"
      manifest="$dst/.hm-managed"
      mkdir -p "$dst"
      if [[ -f "$manifest" ]]; then
        while IFS= read -r name; do
          [[ -n "$name" ]] && rm -rf "''${dst:?}/$name"
        done < "$manifest"
      fi
      : > "$manifest"
      for s in "$src"/*/; do
        name=$(basename "$s")
        [[ -f "$s/SKILL.md" ]] || continue  # skips e.g. Claude Desktop's `synced`
        ${pkgs.rsync}/bin/rsync -rL --chmod=u+rwX --exclude=.git "$s" "$dst/$name/"
        echo "$name" >> "$manifest"
      done
    fi
  '';

  # Configure Claude Code + agy MCP servers & AI skills declaratively
  home.file = {
    ".claude/mcp.json".text = builtins.toJSON mcpConfig;
    # agy global MCP servers (same set as Claude Code)
    ".gemini/config/mcp_config.json" = {
      text = builtins.toJSON mcpConfig;
      force = true; # replaces the empty file agy created
    };
    # agy (Antigravity CLI) global rules -> live symlink to the shared AGENTS.md
    ".gemini/config/AGENTS.md".source =
      config.lib.file.mkOutOfStoreSymlink "/etc/nixos/AGENTS.md";

    # Learnharness
    ".claude/skills/learnharness".source =
    "${inputs.learnharness}/skills/learnharness";
    ".agents/skills/learnharness".source =
    "${inputs.learnharness}/skills/learnharness";

    # Ponytail (single skill)
    ".claude/skills/ponytail".source = "${inputs.ponytail-src}/skills/ponytail";
    ".agents/skills/ponytail".source = "${inputs.ponytail-src}/skills/ponytail";

    # rust-anything skill
    ".claude/skills/rust-anything".source = "${inputs.rust-anything-src}/skills/rust-anything";
    ".agents/skills/rust-anything".source = "${inputs.rust-anything-src}/skills/rust-anything";

    # Project Freeze 2027 (local skill): live symlink so plan/calendar edits need no rebuild;
    # kept outside this repo because it holds a private schedule.
    ".claude/skills/freeze".source =
      config.lib.file.mkOutOfStoreSymlink "/home/lazy/.local/share/claude-skills/freeze";
    ".agents/skills/freeze".source =
      config.lib.file.mkOutOfStoreSymlink "/home/lazy/.local/share/claude-skills/freeze";
  } // claudeSkills // genericSkills // claudeObsidian // obsidianSecondBrain
    // emilSkills // vercelSkills // androidReSkills // janestreetSkills // videoSkills;
}
