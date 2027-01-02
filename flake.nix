{
  description = "NixOS hosts t14, d4080, thoth, rama, m4pro; nix-darwin hosts thea, m4pro";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Only claude-code's recipe, ahead of the channel (home/shell/claudeCodeHost.nix); drop once unstable catches up.
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    mangowm = {
      url = "github:mangowm/mango";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    mangobar = {
      url = "github:mangowm/mangobar";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium = {
      url = "gitlab:ntgn/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-citizen.url = "github:LovingMelody/nix-citizen";
    # No nixpkgs follows: its binary cache only matches its own pin (system/aurora.nix).
    aurora.url = "github:aurora-silicon/nixos-aurora/channel-testing";
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    nixarr = {
      url = "github:nix-media-server/nixarr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }@inputs:
    let
      # Home-manager for var.username from hosts/<name>/home.nix, the same on NixOS and nix-darwin.
      homeManager =
        name:
        { config, ... }:
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "backup";
            extraSpecialArgs = { inherit inputs; };
            users.${config.var.username}.imports = [ ./hosts/${name}/home.nix ];
          };
        };
      # A host is hosts/<name>/configuration.nix plus hosts/<name>/home.nix; its hardware sets nixpkgs.hostPlatform.
      mkHostFrom =
        hostNixpkgs: name:
        hostNixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/${name}/configuration.nix
            home-manager.nixosModules.home-manager
            (homeManager name)
          ];
        };
      mkHost = mkHostFrom nixpkgs;
      # A Mac: the same layout, with nixpkgs.hostPlatform set by system/profiles/mac.nix.
      mkMac =
        name:
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/${name}/configuration.nix
            home-manager.darwinModules.home-manager
            (homeManager name)
          ];
        };
      # `nix flake check` runs these and evaluates every host (including each module's assertions).
      checksFor =
        pkgs:
        import ./checks.nix {
          inherit pkgs;
          src = ./.;
          hosts = inputs.self.nixosConfigurations;
          macs = inputs.self.darwinConfigurations;
        };
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      macPkgs = nixpkgs.legacyPackages.aarch64-darwin;
      # proshell runs on m4pro, so it has that host's nixpkgs.
      armPkgs = inputs.aurora.inputs.nixpkgs.legacyPackages.aarch64-linux;
      proshell = armPkgs.callPackage ./packages/proshell.nix { };
      proshell-session = armPkgs.callPackage ./packages/proshell-session.nix { inherit proshell; };
    in
    {
      checks.x86_64-linux = checksFor pkgs;
      # These build Linux packages (headless sway, every theme's nvf config, the Linux homes' hooks); t14 runs them.
      checks.aarch64-darwin = removeAttrs (checksFor macPkgs) [
        "wlinhibit-exits"
        "themes"
        "hooks-start-nothing"
      ];
      checks.aarch64-linux.proshell = armPkgs.runCommandLocal "proshell-works" { } ''
        if [ -e ${proshell-session}/failures ]; then cat ${proshell-session}/failures >&2; exit 1; fi
        touch $out
      '';
      packages.aarch64-linux = { inherit proshell proshell-session; };
      # Where the oss-audit skill runs an untrusted app; needs /dev/kvm.
      packages.x86_64-linux.audit-vm = import ./packages/audit-vm { inherit nixpkgs pkgs; };
      formatter.x86_64-linux = pkgs.nixfmt-rs;
      formatter.aarch64-darwin = macPkgs.nixfmt-rs;
      ports = builtins.mapAttrs (
        _: (import ./ports.nix { inherit (nixpkgs) lib; }).report
      ) inputs.self.nixosConfigurations;

      # `nix develop` provides the tools for creating keys and editing secrets/
      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = with pkgs; [
          sops
          age
          ssh-to-age
        ];
      };

      nixosConfigurations = {
        t14 = mkHost "t14";
        d4080 = mkHost "d4080";
        thoth = mkHost "thoth";
        rama = mkHost "rama";
        # darwinConfigurations.m4pro is the same laptop's macOS side, in hosts/m4pro.
        m4pro = mkHostFrom inputs.aurora.inputs.nixpkgs "m4pro-nixos";
      };

      darwinConfigurations = {
        thea = mkMac "thea";
        m4pro = mkMac "m4pro";
      };
    };
}
