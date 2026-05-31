{
  description = "NixOS Kubernetes cluster on Proxmox";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
    flake-utils.url = "github:numtide/flake-utils";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    flake-utils,
    disko,
    ...
  } @ inputs: let
    system = "x86_64-linux";
  in
    flake-utils.lib.eachDefaultSystem (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          nixos-anywhere
          go-task
          (writeShellScriptBin "task" "${go-task}/bin/go-task \"$@\"")
        ];
      };
    })
    // {
      nixosConfigurations = {
        k8s-master = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {inherit inputs system;};
          modules = [
            disko.nixosModules.disko
            ./disk-config.nix
            ./hardware-configuration-k8s.nix
            ./k8s-master.nix
          ];
        };

        k8s-worker = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {inherit inputs system;};
          modules = [
            disko.nixosModules.disko
            ./disk-config.nix
            ./hardware-configuration-k8s.nix
            ./k8s-worker.nix
          ];
        };
      };
    };
}
