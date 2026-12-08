{
  description = "Hristo's Mac setup (nix-darwin + home-manager + nix-homebrew)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
  };

  outputs = { self, nixpkgs, nix-darwin, home-manager, nix-homebrew, ... }:
  let
    user = "hridi";
    mkMac = hostname: nix-darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      specialArgs = { inherit user hostname self; };
      modules = [
        ./darwin/common.nix
        nix-homebrew.darwinModules.nix-homebrew
        {
          nix-homebrew = {
            enable = true;
            enableRosetta = false;
            inherit user;
            autoMigrate = true;
          };
        }
        home-manager.darwinModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "hm-backup";
          home-manager.users.${user} = import ./home/default.nix;
        }
      ];
    };
  in {
    darwinConfigurations = {
      "HridisMini" = mkMac "HridisMini";
      # Later: add the MacBook Pro M1 here with its LocalHostName.
    };
  };
}
