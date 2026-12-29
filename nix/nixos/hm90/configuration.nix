# EliteMini HM90
{
  config,
  pkgs,
  lib,
  ...
}:

let
  containerDigestCheck = pkgs.containerDigestCheck config.virtualisation.oci-containers.containers;
in
{
  imports = [
    ../../modules/gdrive-sync.nix
    ../../modules/emby-server.nix
    ../../modules/frigate.nix
    ../../modules/sabnzbd.nix
    ../../modules/sunshine.nix
    ../../modules/wireproxy.nix
    # ../../modules/archivebox.nix
  ];

  # weekly, deleting generations older than 7d (see base-configuration.nix)
  nix.gc.automatic = true;

  # QNAP NAS
  networking.interfaces.qnap0.ipv4.addresses = [
    {
      address = "192.168.13.1";
      prefixLength = 24;
    }
  ];
  services.dnsmasq.settings = {
    # port = 0 is already set in ../../modules/frigate.nix
    interface = [
      "qnap0"
    ];
    dhcp-range = [
      "192.168.13.2,192.168.13.2,12h"
    ];
    dhcp-option = [
      # no option 3 (gateway) -> the QNAP has no route to the internet.
      # NTP is served by hm90's chrony instead (same pattern as the frigate cam).
      # NB: QNAP reads NTP from its own settings, not DHCP - set 192.168.13.1 in
      # Control Panel > System > General Settings > Time.
      "tag:qnap0,42,192.168.13.1"
    ];
    dhcp-host = [
      "24:5E:BE:40:71:2E,192.168.13.2,qnap,infinite"
    ];
  };
  # Serve NTP to the QNAP (chrony itself is enabled in ../../modules/frigate.nix)
  services.chrony.extraConfig = "allow 192.168.13.0/24";

  boot.kernelParams = [
    # Disable USB autosuspend (to fix SSD over USB becoming unreachable)
    "usbcore.autosuspend=-1"
    # Force BOT instead of UAS for the 2TB USB enclosure (Realtek 0bda:9210)
    # to fix Emby's /mnt/2TBm2enclosure becoming unreachable under load.
    # (usbcore.quirks uses a different flag namespace; the :u "ignore UAS"
    # quirk belongs to usb-storage.)
    "usb-storage.quirks=0bda:9210:u"
  ];

  environment.systemPackages = [
    pkgs.mergerfs
  ];

  # Emby's library lives on the QNAP NFS share (emby can't re-path a library, so
  # the share is mounted directly at the path emby already knows).
  # nofail: don't drop to emergency mode if the QNAP is unplugged at boot.
  # automount: if the mount fails (QNAP absent), accesses get an error and the
  #            next access retries, rather than exposing an empty local dir.
  # emby-server waits for this mount in ExecStartPre (see systemd block) so it
  # doesn't start and scan an empty library (purging its DB) if the QNAP is slow.
  fileSystems."/home/james/emby-library" = {
    device = "192.168.13.2:/share/library";
    fsType = "nfs";
    options = [
      "nofail"
      "x-systemd.automount"
      "x-systemd.mount-timeout=10s"
      "noatime"
    ];
  };

  fileSystems."/home/james/music-library" = {
    depends = [
      "/mnt/256GBssd_m2_caz"
      "/mnt/2TBm2enclosure"
    ];
    device = "/mnt/256GBssd_m2_caz:/mnt/2TBm2enclosure";
    fsType = "mergerfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
      "defaults"
      "allow_other" # allow other users to read the mount
      "category.create=ff" # fill drives in mount order
      "minfreespace=1G"
      "fsname=mergerfs-emby-library"
    ];
  };

  programs = {
    emby-server.enable = true;
    ynab-updater = {
      enable = true;
      configDir = "/home/james/.config/ynab-updater";
    };
  };

  networking = {
    firewall = {
      trustedInterfaces = [
        # Point-to-point link to the QNAP alone (no route to the internet). Trusted
        # rather than per-port: besides DHCP (67) and NTP (123), the NFS client can
        # take inbound callbacks/lock traffic on ports that aren't fixed.
        "qnap0"
      ];
      # Allow everything from the home LAN subnet (eno1)
      extraCommands = ''
        iptables -A nixos-fw -i eno1 -s 192.168.178.0/24 -j nixos-fw-accept
      '';
      extraStopCommands = ''
        iptables -D nixos-fw -i eno1 -s 192.168.178.0/24 -j nixos-fw-accept 2>/dev/null || true
      '';
      interfaces.tailscale0 = {
        allowedUDPPorts = [
          22000 # syncthing
          21027 # syncthing
        ];
        allowedTCPPorts = [
          5555 # harmonia
          8384 # syncthing
          22000 # syncthing
        ];
      };
    };
  };

  services = {
    calibre-web = {
      enable = true;
      # package = pkgs.unstable.calibre-web;
      package = pkgs.calibre-web_0-6-27;
      listen.ip = "100.65.97.33";
      options = {
        enableBookUploading = true;
        calibreLibrary = "/home/james/calibre_library";
      };
      group = "calibre";
    };
    calibre-server = {
      enable = true;
      host = "100.65.97.33";
      group = "calibre"; # shared calibre group so both calibre-web & calibre-server can access
      libraries = [
        "/home/james/calibre_library"
      ];
    };
    displayManager.autoLogin = {
      enable = true;
      user = "james";
    };
    harmonia.cache = {
      enable = true;
      # nix-store --generate-binary-cache-key hm90.tail7f031.ts.net harmonia.pem harmonia.pub
      signKeyPaths = [ "/home/james/secrets/harmonia.pem" ];
      settings = {
        bind = "100.65.97.33:5555";
        priority = 30;
      };
    };
    _sunshine = {
      enable = true;
      bindAddress = "100.65.97.33";
      adapterName = "/dev/dri/amd-5700xt-render";
    };
    syncthing = {
      enable = true;
      group = "users";
      user = "james";
      dataDir = "/home/james/syncthing";
      guiAddress = "100.65.97.33:8384"; # hm90.tail7f031.ts.net
      settings = {
        # peers connect over tailscale; the FritzBox refuses UPnP mappings anyway
        options.natEnabled = false;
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
          sm-x510 = {
            id = "Z6RHLYN-DXGQCL2-O4LT7AA-6SVG4KF-2OQDN36-M5D7RCT-S6EM6VS-KSGTDQ7";
            autoAcceptFolders = true;
          };
          ios12 = {
            id = "QVK42FI-XKHXEV3-5OZXZXG-RX6Z2N7-4ATD6DW-UVKPYRO-ICLP2PR-PBEUXAY";
            autoAcceptFolders = true;
          };
        };
        folders = {
          "calibre-library" = {
            path = "/home/james/calibre_library";
            versioning = {
              type = "simple";
              cleanupIntervalS = 60;
              params = {
                keep = "1";
                cleanoutDays = "30";
              };
            };
            devices = [
              "fwk"
              "lunar-fwk"
              "sm-x510"
            ];
          };
          "notes" = {
            path = "/home/james/notes";
            maxConflicts = 0;
            devices = [
              "ios12"
              "fwk"
              "lunar-fwk"
            ];
          };
          "storyteller" = {
            path = "/var/lib/storyteller/data";
            type = "sendonly";
            devices = [
              "fwk"
              "lunar-fwk"
            ];
          };
          "arr_backup" = {
            path = "/home/james/arr_backup";
            type = "sendonly";
            devices = [
              "fwk"
              "lunar-fwk"
            ];
          };
        };
      };
    };
    tailscale = {
      enable = true;
      package = pkgs.unstable.tailscale;
      extraSetFlags = [ "--accept-routes" ];
      useRoutingFeatures = "both";
    };
    webdav = {
      enable = true;
      user = "james";
      group = "users";
      settings = {
        address = "100.65.97.33";
        port = 8765;
        users = [
          {
            username = "tailscale";
            password = "{bcrypt}$2a$10$IpwXDJqyZpUAjzNo4UFlwOblcZTU4BZjK/E23EYinOrzzZPYGH.ci";
            permissions = "CRUD";
            directory = "/home/james/bookmarks_sync/floccus_webdav";
          }
        ];

      };
    };

  };

  systemd = lib.attrsets.recursiveUpdate pkgs.systemd-services {
    # pet the SP5100 TCO hardware watchdog so a hard kernel hang (e.g. a failed amdgpu reset
    # on the 5700 XT) reboots the box after 60s instead of sitting dead until power-cycled
    settings.Manager.RuntimeWatchdogSec = "60s";
    # QNAP NAS USB NIC - see comment above networking.interfaces.qnap0
    network.links."10-qnap0" = {
      matchConfig.MACAddress = "4c:e1:73:42:3e:d3";
      linkConfig.Name = "qnap0";
    };
    # don't start emby against an unmounted (empty) library dir
    services.emby-server.serviceConfig = {
      ExecStartPre = lib.mkBefore [
        "${pkgs.bash}/bin/bash -c 'until ${pkgs.util-linux}/bin/findmnt -t nfs,nfs4 /home/james/emby-library >/dev/null; do ls /home/james/emby-library >/dev/null 2>&1; sleep 5; done'"
      ];
      TimeoutStartSec = "infinity";
    };

    services.redis-immich.serviceConfig = {
      TimeoutStartSec = "10min";
      Restart = "on-failure";
      RestartSec = "10s";
    };
    services.redis-dawarich.serviceConfig = {
      TimeoutStartSec = "10min";
      Restart = "on-failure";
      RestartSec = "10s";
    };

    # rootless DOCKER_HOST is created as /run/user/1000/docker.sock but services
    # using docker expect it to be at /run/docker.sock (e.g. storyteller)
    # FIXME remove
    # "L /run/docker.sock - james users - /run/user/1000/docker.sock"
    tmpfiles.rules = [
      "Z  /var/lib/storyteller 0770 storyteller storyteller -"
      "A+ /var/lib/storyteller - - - - group:storyteller:rwx"
      "a+ /var/lib/storyteller - - - - default:group:storyteller:rwx"
    ];
    # services.storyteller.serviceConfig.ExecStartPre = lib.mkMerge [
    #   (lib.mkBefore pkgs.tailscaleWaitOnline)
    #   # rootless docker is a user system service, so cannot be specified in this
    #   # service's After. Instead just wait the 30s it takes for docker to start.
    #   "${pkgs.bash}/bin/bash -c 'sleep 30;'"
    # ];
    services.storyteller.after = pkgs.tailscaleAfter;
    services.storyteller.wantedBy = pkgs.tailscaleWantedBy;
    services.storyteller.requires = pkgs.tailscaleRequires;
    services.storyteller.serviceConfig.StartLimitBurst = 0;
    services.storyteller.serviceConfig.RestartSec = 30;

    services.calibre-web.serviceConfig.BindPaths = [ "/home/james/calibre_library" ];
    services.calibre-web.serviceConfig.ProtectHome = lib.mkForce "tmpfs";
    services.calibre-web.after = pkgs.tailscaleAfter;
    services.calibre-web.wantedBy = pkgs.tailscaleWantedBy;
    services.calibre-web.requires = pkgs.tailscaleRequires;

    services.calibre-server.serviceConfig.BindPaths = [ "/home/james/calibre_library" ];
    services.calibre-server.serviceConfig.ProtectHome = lib.mkForce "tmpfs";
    services.calibre-server.after = pkgs.tailscaleAfter;
    services.calibre-server.wantedBy = pkgs.tailscaleWantedBy;
    services.calibre-server.requires = pkgs.tailscaleRequires;

    services.webdav.after = pkgs.tailscaleAfter;
    services.webdav.wantedBy = pkgs.tailscaleWantedBy;

    services.ynab-updater-hl.after = pkgs.tailscaleAfter;
    services.ynab-updater-hl.requires = pkgs.tailscaleRequires;

    services.ynab-updater-saxo.after = pkgs.tailscaleAfter;
    services.ynab-updater-saxo.requires = pkgs.tailscaleRequires;

    # see containerDigestCheck in ../../overlays/systemd-services.nix
    services.container-digest-check = containerDigestCheck.service;
    timers.container-digest-check = containerDigestCheck.timer;
  };

  users.groups.calibre = { };
  users.users.calibre-server.extraGroups = [ "calibre" ];
  users.users.calibre-web.extraGroups = [ "calibre" ];
  users.users.james.extraGroups = [
    "calibre"
    "storyteller"
  ];
  users.groups.storyteller = {
    gid = 5000;
  };
  users.users.storyteller = {
    isSystemUser = true;
    uid = 5000;
    group = "storyteller";
    home = "/var/lib/storyteller";
    description = "Storyteller service user";
    createHome = false;
    linger = true;
    subUidRanges = [
      {
        startUid = 10000;
        count = 15000;
      }
    ];
    subGidRanges = [
      {
        startGid = 10000;
        count = 15000;
      }
    ];
  };
  virtualisation = {
    containers.enable = true;
    oci-containers = {
      backend = "podman";
      containers = {
        storyteller = {
          podman.user = "storyteller";
          serviceName = "storyteller";
          # pinned by digest (was :latest); to update, get the current digest of :latest
          # (no pull needed, the service pulls the pinned digest itself) with
          # `nix run nixpkgs#skopeo -- inspect --raw docker://registry.gitlab.com/storyteller-platform/storyteller:latest | sha256sum`
          image = "registry.gitlab.com/storyteller-platform/storyteller@sha256:664bede324528b619bfe2439084ec7965ee317468f845dfdd5ee020a583eab0f";
          ports = [
            "100.65.97.33:8001:8001"
          ];
          volumes = [
            "/var/lib/storyteller/data:/data:U"
            "/home/james/secrets/storyteller:/run/secrets/secret_key:ro"
          ];
          environment = {
            STORYTELLER_SECRET_KEY_FILE = "/run/secrets/secret_key";
            PUID = "0";
            PGID = "0";
          };
        };
      };
    };
  };
}
