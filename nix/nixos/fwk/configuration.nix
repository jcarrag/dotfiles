# Framework 13 7040
{
  pkgs,
  lib,
  ...
}:

{
  imports = [
    ../../modules/1password-ssh.nix
    ../../modules/fingerprint.nix
    ../../modules/immich-camera-sync.nix
    ../../modules/gdrive-sync.nix
    ../../modules/hyprland-notifier.nix
    ../../modules/opensnitch.nix
    ../../modules/sunshine.nix
    ../../modules/tailscale-drive.nix
    ../../modules/wireplumber-bap-autoswitch.nix
    ../../modules/wireproxy.nix
  ];

  # https://alexbakker.me/post/nixos-pci-passthrough-qemu-vfio.html
  # https://forum.level1techs.com/t/nixos-vfio-pcie-passthrough/130916
  boot.kernelParams = [
    "intel_iommu=on"
    # https://bbs.archlinux.org/viewtopic.php?id=302499
    # https://community.frame.work/t/fw13-amd-ui-freeze/64555/11
    "amdgpu.dcdebugmask=0x10"

    "pcie_ports=native"
    "pci=realloc,hpmmiosize=128M,hpmmioprefsize=16G"
  ];

  networking.firewall.interfaces.tailscale0 = {
    allowedUDPPorts = [
      22000 # syncthing
      21027 # syncthing
    ];
    allowedTCPPorts = [
      8080 # metro
      8081 # metro
      9001 # metro
      9002 # metro
      5555 # harmonia
      8384 # syncthing
      22000 # syncthing
    ];
  };

  programs.bash.hyprland-notifier.enable = true;

  services = {
    harmonia.cache = {
      enable = true;
      # nix-store --generate-binary-cache-key fwk.tail7f031.ts.net harmonia.pem harmonia.pub
      signKeyPaths = [ "/home/james/secrets/harmonia.pem" ];
      settings = {
        bind = "100.124.115.79:5555";
        priority = 30;
      };
    };
    _sunshine = {
      enable = true;
      bindAddress = "100.124.115.79";
      adapterName = "/dev/dri/amd-igpu-render";
    };
    syncthing = {
      enable = true;
      group = "users";
      user = "james";
      dataDir = "/home/james/syncthing";
      guiAddress = "100.124.115.79:8384"; # fwk.tail7f031.ts.net
      settings = {
        devices = {
          hm90 = {
            id = "IEYHIZK-64FMYVQ-BUFCRXV-H5HXUE3-GI6LX52-6MKQTWA-TKBG4CD-DEBK5AY";
            autoAcceptFolders = true;
          };
          fwk = {
            id = "YJUN6RQ-M6J4OLM-AHX5T5E-R3EQZL2-63Y7SYJ-234K2G2-LZEXEON-6HDYUAX";
            autoAcceptFolders = true;
          };
          lunar-fwk = {
            id = "LE2NRU6-MD4PBOO-VEOTVRO-6GUGP53-2C2LL3L-WHU6MFN-2L3657P-MZHN2Q4";
            autoAcceptFolders = true;
          };
          ios12 = {
            id = "QVK42FI-XKHXEV3-5OZXZXG-RX6Z2N7-4ATD6DW-UVKPYRO-ICLP2PR-PBEUXAY";
            autoAcceptFolders = true;
          };
        };
        folders = {
          "notes" = {
            path = "/home/james/notes";
            maxConflicts = 0;
            devices = [
              "ios12"
              "hm90"
              "lunar-fwk"
            ];
          };
          "storyteller" = {
            path = "/home/james/storyteller";
            type = "receiveonly";
            versioning = {
              type = "simple";
              cleanupIntervalS = 60;
              params = {
                keep = "1";
                cleanoutDays = "30";
              };
            };
            devices = [
              "hm90"
            ];
          };
          "arr_backup" = {
            path = "/home/james/arr_backup";
            type = "receiveonly";
            versioning = {
              type = "simple";
              cleanupIntervalS = 60;
              params = {
                keep = "1";
                cleanoutDays = "30";
              };
            };
            devices = [
              "hm90"
            ];
          };
        };
      };
    };
    tailscale = {
      enable = true;
      package = pkgs.unstable.tailscale;
      extraSetFlags = [ "--accept-routes" ];
    };
  };

  systemd = lib.attrsets.recursiveUpdate pkgs.systemd-services {
  };

  virtualisation.docker.rootless = {
    enable = true;
    setSocketVariable = true;
  };

  # claude-sandbox (gridshare-edge) needs `--userns=keep-id` so claudeuser
  # maps to host uid 1000; rootless docker has no equivalent (container uid
  # 1000 -> host 100999), so the sandbox is run with podman instead.
  virtualisation.podman.enable = true;
}
