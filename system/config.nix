{ inputs, lib, config, pkgs, ... }:
{
  # Shared overlays (common to all hosts).
  nixpkgs.overlays = [
    (final: prev: let
      stable = import inputs.nixpkgs-azure {
        inherit (prev.stdenv.hostPlatform) system;
        config.allowUnfree = true;
      };
    in {
      # nixpkgs ships 4.8.0, whose host targets net8.0 and cannot load the
      # Microsoft.Extensions.* 10.x assemblies a .NET 10 isolated worker app
      # binds against. 4.15.1 targets net10.0. See pkgs/azure-functions-core-tools.
      azure-functions-core-tools =
        final.callPackage ../pkgs/azure-functions-core-tools/package.nix { };

      # azure-cli on nixos-unstable needs fabric, which nixpkgs marks broken
      # whenever invoke >= 3. See the nixpkgs-azure input in flake.nix for the
      # full reasoning; short version: unstable has invoke 3.0.3, fabric only
      # supports invoke 2.x, and the incompatibility is real (fabric fails 20
      # of its own tests against invoke 3). So take azure-cli from 25.11, which
      # still has invoke 2.2.0 and a working fabric.
      #
      # Two alternatives were tried and rejected:
      #  - pinning invoke to 2.2.0 via pythonPackagesExtensions: correct, but
      #    invoke is in the closure of torch/django/pyarrow/alembic/starlette,
      #    so it forces all of them to rebuild from source and OOMs this box.
      #  - relaxing fabric's invoke pin: builds only if you also skip its test
      #    suite, which is hiding a genuine runtime break, not fixing it.
      azure-cli = stable.azure-cli;

      # tectonic 0.17 on unstable fails to build: its aws-lc-sys is told to use a
      # system AWS-LC that nixpkgs doesn't provide. 25.11's 0.15 is cached.
      # Drop this once unstable builds again.
      tectonic = stable.tectonic;

      # conan 2.32 on unstable pins python-dateutil<3 but unstable ships 4.0.0,
      # so pythonRuntimeDepsCheck fails. 25.11's 2.21 isn't cached, so it builds
      # locally, and test_create_pip_manager pip-installs in the sandbox (no network).
      # Drop once fixed.
      conan = stable.conan.overridePythonAttrs (old: {
        disabledTests = (old.disabledTests or [ ]) ++ [ "test_create_pip_manager" ];
      });

      # nixpkgs names it proton-vpn but its dist metadata says proton-vpn-gtk-app,
      # so pythonMetadataCheck fails. Naming only, no runtime effect. Upstream did the
      # same in nixpkgs b1ab9bf05211; drop this once nixos-unstable includes it.
      proton-vpn = prev.proton-vpn.overridePythonAttrs { dontCheckPythonMetadata = true; };
    })
  ];

  # Shared Nix settings (common to all hosts).
  nix = let
    flakeInputs = lib.filterAttrs (_: lib.isType "flake") inputs;
  in {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      flake-registry = "";
      # Point <nixpkgs> & friends at the flake inputs. nix.nixPath is now a
      # rename of this option, so reading it here would be self-referential.
      nix-path = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;
    };
    channel.enable = false;

    registry = lib.mapAttrs (_: flake: { inherit flake; }) flakeInputs;

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  # --- Settings every host shares; host files keep only what differs. ---
  nixpkgs.config.allowUnfree = true;

  networking.networkmanager.enable = true;
  networking.networkmanager.wifi.powersave = true;

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [ icu ];

  programs.zsh.enable = true;
  # authorized SSH keys are set per host: each machine trusts a different set
  users.users.jgjo = {
    isNormalUser = true;
    shell = pkgs.zsh;
    # docker: the quickshell menu lists/starts containers (root-equivalent access)
    # networkmanager: NixOS polkit rule lets this group change NM connections, so Proton VPN reconnects without a password prompt
    extraGroups = [ "wheel" "docker" "networkmanager" ];
  };

  home-manager.extraSpecialArgs = { inherit inputs; inherit (config.networking) hostName; };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
  };

  time.timeZone = "Europe/Copenhagen";
  i18n.defaultLocale = "en_DK.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "da_DK.UTF-8";
    LC_IDENTIFICATION = "da_DK.UTF-8";
    LC_MEASUREMENT = "da_DK.UTF-8";
    LC_MONETARY = "da_DK.UTF-8";
    LC_NAME = "da_DK.UTF-8";
    LC_NUMERIC = "da_DK.UTF-8";
    LC_PAPER = "da_DK.UTF-8";
    LC_TELEPHONE = "da_DK.UTF-8";
    LC_TIME = "da_DK.UTF-8";
  };
  console.font = "Lat2-Terminus16";
  console.keyMap = "dk-latin1";

  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
    # Manrope (the Quickshell menu's UI font) was dropped from nixpkgs; just its variable TTF from google/fonts.
    (runCommand "manrope" {
      src = fetchurl {
        url = "https://raw.githubusercontent.com/google/fonts/b31870aff700ab7a1d74fa0c6887d95beb9e0037/ofl/manrope/Manrope%5Bwght%5D.ttf";
        name = "Manrope.ttf";
        hash = "sha256-OuEcSdsEVaPMM+N9OA8g/bjH+LQdwHYlwXfj2HqdauY=";
      };
    } "install -Dm444 $src $out/share/fonts/truetype/Manrope.ttf")
  ];

  virtualisation.docker.enable = true;

  # Wireshark: allows non-root packet capture
  programs.wireshark.enable = true;
  users.extraGroups.wireshark.members = [ "jgjo" ];

  services.flatpak.enable = true;

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
}
