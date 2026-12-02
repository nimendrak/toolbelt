{
  description = "Nimendra's Macs";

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
  };

  outputs = { nix-darwin, home-manager, ... }:
    let
      user = "nimendrak";
      mac = modules: nix-darwin.lib.darwinSystem {
        specialArgs = { inherit user; };
        modules = [
          ./modules/darwin.nix
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "before-nix";
            home-manager.extraSpecialArgs = { inherit user; };
            home-manager.users.${user}.imports = [ ./modules/home.nix ];
          }
        ] ++ modules;
      };
    in
    {
      darwinConfigurations = {
        air = mac [ ./hosts/air.nix ];
        studio = mac [ ];
      };
    };
}
