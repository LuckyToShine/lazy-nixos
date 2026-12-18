{
  description = "NixOS configuration";

  inputs = {
    # Pinned nixpkgs commit
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    inir = {
      url = "github:snowarch/inir";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rea-flake = { 
      url = "github:Fractal-Tess/rea-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    graphify-src = {
      url = "github:Graphify-Labs/graphify";
      flake = false;
    };

    rust-asc-src = {
      url = "git+https://github.com/MG1937/rust_ASC?submodules=1";
      flake = false;
    };

    rust-anything-src = {
      url = "github:erkamyaman/rust-anything";
      flake = false;
    };

    agy-fast-src = {
      url = "github:INK-Q/agy-fast";
      flake = false;
    };

    # AI Skills & Prompts
    ponytail-src = {
      url = "github:DietrichGebert/ponytail";
      flake = false;
    };

    agent-skills-src = {
      url = "github:addyosmani/agent-skills";
      flake = false;
    };

    # Obsidian second-brain skills
    claude-obsidian-src = {
      url = "github:AgriciDaniel/claude-obsidian";
      flake = false;
    };

    obsidian-second-brain-src = {
      url = "github:eugeniughelbur/obsidian-second-brain";
      flake = false;
    };

    learnharness ={
      url = "github:amosblomqvist/learnharness";
      flake = false;
    };

    emil-skills-src = {
      url = "github:emilkowalski/skills";
      flake = false;
    };

    vercel-skills-src = {
      url = "github:vercel-labs/skills";
      flake = false;
    };

    android-re-skill-src = {
      url = "github:SimoneAvogadro/android-reverse-engineering-skill";
      flake = false;
    };

    janestreet-skills-src = {
      url = "github:janestreet/agent_skills";
      flake = false;
    };

    # Video / motion skills (hyperframes-registry, gsap-core, gsap-plugins,
    # impeccable, remotion-maps, ffmpeg-skill)
    hyperframes-src = {
      url = "github:heygen-com/hyperframes";
      flake = false;
    };

    gsap-skills-src = {
      url = "github:greensock/gsap-skills";
      flake = false;
    };

    impeccable-src = {
      url = "github:pbakaus/impeccable";
      flake = false;
    };

    remotion-skills-src = {
      url = "github:remotion-dev/skills";
      flake = false;
    };

    ffmpeg-skill-src = {
      url = "github:kajisho5/ffmpeg-skill";
      flake = false;
    };

    # Rust toolchain with the wasm32 target (THORN)
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-matlab = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "gitlab:doronbehar/nix-matlab";
    };
    nix-claude-code = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "github:ryoppippi/nix-claude-code";
    };

    # Claude Desktop (official .deb repack, kept current by numtide)
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    minegrub-world-sel-theme = {
      url = "path:/home/lazy/.local/share/minegrub-world-sel-theme";
      flake = false;
    };

    # Thorn desktop build. Local checkout: the GitHub repo is private and
    # `sudo nixos-rebuild` fetches as root, which has no GitHub login.
    # Pick up new commits with: nix flake update thorn
    thorn = {
      url = "git+file:///home/lazy/thorn";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spotifast = {
      url = "github:crmne/spotifast";
    };

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, nix-matlab, nix-claude-code, ... }@inputs: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {
        inherit inputs;
        zen-browser = inputs.zen-browser;
      };
      modules = [
        ./configuration.nix
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.lazy = import ./home.nix;
        }
      ];
    };
  };
}
