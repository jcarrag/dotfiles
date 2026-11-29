{
  pkgs,
  config,
  lib,
  ...
}:

let
  unstable = pkgs.unstable;
in
{

  imports = [
    ../modules/anki.nix
  ];

  boot = {
    kernelPackages = unstable.linuxPackages_latest;
    # kernelPackages = pkgs.linuxPackages_latest;
    loader.systemd-boot.enable = true;
    loader.systemd-boot.configurationLimit = 10;
    loader.efi.canTouchEfiVariables = true;
    # Let services bind to their tailscale 100.x address before tailscaled has
    # assigned it, so nothing has to poll/wait for tailscale at boot. The kernel
    # starts delivering to the socket as soon as the address appears.
    kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;
    kernel.sysctl."net.ipv6.ip_nonlocal_bind" = 1;
  };

  environment.systemPackages =
    with pkgs;
    [
      ### Communication
      unstable.discord
      unstable.signal-desktop
      ### eGPU
      unstable.intel-gpu-tools
      unstable.mesa-demos
      unstable.radeontop
      unstable.vulkan-tools
      ### Misc
      aoe-2-de
      unstable.atuin
      unstable.blesh
      brave
      calibre
      unstable.chiaki
      entr
      evince
      koreader
      google-chrome
      numbat
      unstable.obsidian
      sunshine
      spotify
      unstable.starship
      unstable.telegram-desktop
      vlc
      ### Programming
      gdb
      unstable.go
      pkg-config
      (openssl.dev)
      unstable.saleae-logic-2
      unstable.treefmt
      tio # serial tool
      ## C++
      gcc
      ## Rust
      unstable.cargo
      unstable.rustc
      unstable.rust-script
      unstable.rustfmt
      ## Javascript
      nodejs
      prettierd
      ## Nix
      nix-search # nixos-search offline
      nix-tree # closure inspector
      nix-index
      nix-prefetch-scripts
      ## Python
      python3Minimal
      ## Scala
      sbt
      coursier
      ### Services
      sshfs
      unstable.tailscale
      wireguard-tools
      tmate-connect
      screen
      tmux
      ### Networking
      socat
      tcpdump
      traceroute
      wireshark
      ### System
      arandr
      d-spy # d-bus monitor
      bustle # d-bus monitor
      catppuccin-cursors.mochaMauve
      comma # run any program without installation
      dnsmasq
      sunsetr # unstable + overlay patch, see nix/overlays/sunsetr.nix
      hyprsunset
      feh # image viewer
      file
      hexyl # binary viewer
      adwaita-icon-theme
      zenity
      gnupg
      gparted
      grim # wayland screenshots
      hfsprogs # gparted dep
      inotify-tools
      unstable.lurk
      ntfsprogs # gparted dep
      numbat # cli scientific calculator
      hicolor-icon-theme
      libsecret
      lm_sensors
      openvpn
      pulseaudioFull
      paprefs # pulseaudio preferences
      pasystray # pulseaudio systray
      pavucontrol # pulseaudio volume control
      pwvucontrol # pipewire
      qpwgraph # pipewire
      crosspipe # pipewire
      rofi
      slurp # wayland paste to stdout
      sox # audio lib used by cli
      syncthingtray
      swaynotificationcenter
      alacritty
      update-resolv-conf
      waybar
      xclip
      vulkan-tools
      nvtopPackages.amd
      ### Util
      immich-upload-google-takeout
      asciicharts
      bandwhich
      bat
      binutils-unwrapped
      briss # pdf crop
      busybox
      # k2pdfopt # pdf crop for kindle [broken]
      cntr
      dig
      dhcpdump
      ffmpeg-full
      fq
      jq
      jqp
      gitFull
      git-crypt
      github-cli
      glances
      gnome-connections # vnc client
      btop
      htop
      nvtopPackages.amd
      fd
      libnotify
      lshw
      lsof
      mitmproxy
      ncdu # directory size tui
      p7zip
      pciutils
      powertop
      remmina
      rename
      ripgrep
      stow
      unstable.strace-tui
      tldr
      tree
      usbutils
      watchexec
      wf-recorder # screen record: `wf-recorder -g "$(slurp) --audio --file=recording_with_audio.mp4"`
      which
      wl-clipboard # wayland clipboard
      wlogout
      zip
      # ratatui
      binsider # cli binary analysis
      csvlens # cli csv viewer
      oxker # cli docker viewer
      doxx # cli docx viewer
    ]
    ++ scripts;

  fonts = {
    enableDefaultPackages = true;
    packages =
      with pkgs;
      [
        noto-fonts
        noto-fonts-cjk-sans
        font-awesome
        powerline-fonts
        powerline-symbols
        adwaita-icon-theme
      ]
      ++ builtins.filter lib.attrsets.isDerivation (builtins.attrValues pkgs.nerd-fonts);
  };

  hardware = {
    acpilight.enable = true;
    enableRedistributableFirmware = true;
    saleae-logic.enable = true;
    bluetooth = {
      enable = true;
      package = pkgs.bluez.overrideAttrs (oldAttrs: {
        configureFlags = oldAttrs.configureFlags ++ [ "--enable-sixaxis" ];
      });
      settings = {
        General = {
          Experimental = true;
          # Enables the kernel ISO socket, which BAP (LE Audio / LC3) needs
          KernelExperimental = true;
          FastConnectable = true;
        };
        Policy = {
          AutoEnable = true;
        };
      };
      input.General = {
        # Stop bluez from tearing down idle links
        IdleTimeout = 0;
      };
    };
    brillo.enable = true;
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        vulkan-loader
        vulkan-validation-layers
        vulkan-extension-layer
      ];
    };
  };

  i18n = {
    defaultLocale = "en_GB.UTF-8";
    inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5 = {
        addons = with pkgs; [
          fcitx5-mozc
          fcitx5-gtk
        ];
        waylandFrontend = true;
      };
    };
  };

  location.provider = "geoclue2";

  networking = {
    resolvconf.dnsExtensionMechanism = false; # this broke wifi for a hostel router
    firewall = {
      enable = true;
      # Services bound to the tailscale 100.x address (or opened only on
      # tailscale0 elsewhere) are meant to be reachable from the whole tailnet.
      trustedInterfaces = [ "tailscale0" ];
      allowedTCPPorts = [
        5000 # airplay
        5001 # airplay
        6001 # airplay
        6002 # airplay
        8000 # python -m SimpleHTTPServer
        7000 # airplay
      ];
      allowedUDPPorts = [
        6001 # airplay
        6002 # airplay
        7000 # airplay
      ];
      checkReversePath = "loose";
    };
    # Cloudflare over DNS-over-TLS (hostname after # is used for cert validation).
    # NetworkManager is told to ignore DHCP-supplied DNS so these are actually used
    # rather than the router; see services.resolved for the DoT mode.
    nameservers = [
      "1.1.1.1#cloudflare-dns.com"
      "1.0.0.1#cloudflare-dns.com"
      "2606:4700:4700::1111#cloudflare-dns.com"
      "2606:4700:4700::1001#cloudflare-dns.com"
    ];
    networkmanager = {
      enable = true;
      plugins = [
        pkgs.networkmanager-openvpn
      ];
      connectionConfig = {
        "ipv4.ignore-auto-dns" = true;
        "ipv6.ignore-auto-dns" = true;
      };
    };
    search = [ "tail7f031.ts.net" ];
  };

  nix = {
    nixPath = pkgs.lib.mapAttrsToList (key: value: "${key}=${value.to.path}") (
      pkgs.lib.filterAttrs (key: value: value ? to.path) config.nix.registry
    );
    extraOptions = ''
      connect-timeout = 1
    '';
    # enabled per-host with `nix.gc.automatic = true;`
    gc.dates = "weekly";
    gc.options = "--delete-older-than 7d";
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
        "dynamic-derivations"
        "ca-derivations"
        "recursive-nix"
      ];
      auto-optimise-store = true;
      substituters = [
        # disabled because: https://github.com/NixOS/nix/issues/6901
        # "http://hm90.tail7f031.ts.net:5000" # harmonia
        # "http://fwk.tail7f031.ts.net:5000" # harmonia
        "https://cache.nixos.org/"
      ];
      trusted-public-keys = [
        "hm90.tail7f031.ts.net:MCfNHw7zYy994pMsO/bq1aduiMirFR5tuXYNv4/LAj8=" # harmonia
        "fwk.tail7f031.ts.net:VH6U0MFW2pggLXy51YiAGvr8gnC37HYLsM+6Nm1ivZU=" # harmonia
        "lunar-fwk.tail7f031.ts.net:uw0LlVOHeb06LtOH/weFSXh0YfI/ZwK5mYjN4Jjk7rs=" # harmonia
        "cache.iog.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ="
        "jcarrag.cachix.org-1:FA5BLvAZdzLaJztyyou115tAQjT1cQsiAG03dm0AdvI="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
      # not used by default; only when a flake (nixConfig) or command asks for them
      trusted-substituters = [
        "https://cache.iog.io"
        "https://jcarrag.cachix.org"
        "https://nix-community.cachix.org"
      ];
      trusted-users = [
        "root"
      ];
    };
  };

  nixpkgs.config = {
    allowUnfree = true;
    allowBroken = true;
    permittedInsecurePackages = [
      "mupdf-1.17.0" # k2pdfopt dep
      # FIXME immich 2.x is EOL in nixpkgs 26.05 (CVE-2026-59258, CVE-2026-82272); upgrade to 3.x (unstable)
      "immich-2.7.5"
    ];
    # necessary for wayland
    # https://github.com/NixOS/nixpkgs/issues/162562#issuecomment-1229444338
    packageOverrides = pkgs: {
      steam = pkgs.steam.override {
        # steam's runtime container can't find mesa's gbm backend on nixos, so pipewire capture
        # falls back from dmabuf to shm ("Couldn't create GBM device" in streaming_log.txt)
        extraEnv.GBM_BACKENDS_PATH = "/run/opengl-driver/lib/gbm";
        extraPkgs =
          pkgs: with pkgs; [
            libxcursor
            libxi
            libxinerama
            libxscrnsaver
            libpng
            libpulseaudio
            libvorbis
            stdenv.cc.cc.lib
            libkrb5
            keyutils
          ];
      };
    };

  };

  programs = {
    _1password.enable = true;
    _1password-gui = {
      enable = true;
      polkitPolicyOwners = [ "james" ];
    };
    anki = {
      enable = true;
      addons = [
        {
          ankiWebId = "3918629684";
          patches = [ pkgs.ankiJapanesePatch ];
          sha256 = "sha256-yvhTyuu3FPM6P2rjWeV87jujnke8tBi+Pj1hGUDeOa8=";
        }
        {
          ankiWebId = "2413435972";
          patches = [ pkgs.ankiJapaneseExampleSentencesPatch ];
          addonConfig = {
            maxPermanent = 2;
            maxShow = 2;
            noteTypes = [ "Japanese (recognition&recall)" ];
          };
          sha256 = "sha256-V3R/diLJCIgZRmz35/5QBTztf10hqhryvTp69UrWfj4=";
        }
        {
          # True retention
          ankiWebId = "613684242";
          sha256 = "sha256-MDDscb6XoJDkXyx7puY9y7EbOxZVGZXcmD1R1g2207g=";
        }
        {
          # Edit field during review
          ankiWebId = "385888438";
          sha256 = "sha256-o/6kUXPU7TyMRRne43tJD4DQmhakjm1hyoKUorb+thU=";
        }
      ];
    };
    autojump.enable = true;
    bash.completion.enable = true;
    command-not-found.dbPath = "/home/james/.cache/nix-index/files";
    direnv.enable = true;
    firefox = {
      enable = true;
      preferences = {
        # don't hide URL bar & bookmarks in fullscreen
        "browser.fullscreen.autohide" = true;
        # when firefox goes fullscreen fit to window size
        "full-screen-api.ignore-widgets" = true;
        # pin location (https://news.ycombinator.com/item?id=45986097)
        "geo.provider.network.url" =
          ''data:application/json,{"location": {"lat": 51.47, "lng": 0.01}, "accuracy": 128.0}'';
        # extensions' menus are blurry & oversized in wayland
        "widget.wayland.fractional-scale.enabled" = false;
        # defer to 1password
        "browser.formfill.enable" = false;
        # firefox doesn't support streaming mkv yet - https://bugzilla.mozilla.org/show_bug.cgi?id=2000420
        "media.mkv.enabled" = pkgs.throwAfterDate "2026-12-1" false;
      };
      policies = {
        Containers = {
          Default = [
            # there's no way to provide the socks config via a policy so add manually
            {
              name = "mozillavpn";
              icon = "chill";
              color = "turquoise";
            }
          ];
        };
      };
    };
    fzf = {
      keybindings = true;
      fuzzyCompletion = true;
    };
    git = {
      enable = true;
      config = [
        {
          user = {
            name = "James Carragher";
            email = "james@carragher.dev";
          };
        }
        {
          push = {
            default = "simple";
            autoSetupRemote = true;
          };
        }
        # {
        #   rebase = {
        #     autoSquash = true;
        #     autoStash = true;
        #     rebaseMerges = true; # == no-rebase-cousins
        #     updateRefs = true;
        #   };
        # }
        {
          rerere = {
            enabled = true;
            autoupdate = true;
          };
        }
        {
          core = {
            editor = "nvim";
            pager = "${pkgs.delta}/bin/delta";
            excludesfile = pkgs.writeText "gitignore" ''
              .direnv/
              result
              Session.vim
              .claude/
            '';
          };
        }
        {
          interactive = {
            diffFilter = "${pkgs.delta}/bin/delta --color-only";
          };
        }
        {
          delta = {
            navigate = true;
            line-numbers = true;
            hyperlinks = true;
          };
        }
        {
          merge = {
            conflictStyle = "zdiff3";
          };
        }
        {
          alias = {
            co = "checkout";
            br = "branch";
            ci = "commit";
            st = "status";
            logs = "!git log --oneline | fzf --multi --preview 'git show {+1}'";
            last = "log -1 HEAD";
            tree = "log --graph --decorate --pretty=oneline --abbrev-commit";
            changelog = "!git log --reverse --pretty=format:'* %s' \"$1\"..\"$2\" #";
            prodlog = "!git tag -l --sort=creatordate --format='%(refname:short)' | grep production | tail -2 | tr '\n' ' ' | xargs -n2 sh -c 'printf \"$0..$1\n\n\"; git changelog $0 $1' #";
            needsdeploy = "!git tag -l --sort=creatordate --format='%(refname:short)' | grep production | tail -1 | xargs -n1 sh -c 'printf \"$0..HEAD\n\n\"; git changelog $0 HEAD' #";
            root = "rev-parse --show-toplevel";
            amend = "commit --amend --no-edit";
            update = "!f() { git fetch --no-write-fetch-head origin \"+$1:$1\"; }; f";
            bdiff = ''!f(){ git diff $(git merge-base $1 $2) $2 "''${@:3}"; }; f'';
            diff-side-by-side = "-c delta.features=side-by-side diff";
            bdiff-side-by-side = "-c delta.features=side-by-side bdiff";
          };
        }
        {
          submodule = {
            recurse = true;
          };
        }
        {
          pull = {
            ff = "only";
          };
        }
        {
          init = {
            defaultBranch = "master";
          };
        }
        {
          "filter \"lfs\"" = {
            process = "git-lfs filter-process";
            required = "true";
            clean = "git-lfs clean -- %f";
            smudge = "git-lfs smudge -- %f";
          };
        }
      ];
    };
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };
    hyprland = {
      enable = true;
      withUWSM = true;
      package = unstable.hyprland;
      # portalPackage = unstable.xdg-desktop-portal-wlr;
      portalPackage = unstable.xdg-desktop-portal-hyprland;
      xwayland.enable = true;
    };
    hyprlock.enable = true; # also turns on services.hypridle by default (disabled below)
    mosh.enable = true; # MObile SHell - network resilient SSH
    nix-ld = {
      enable = true;
      libraries = with pkgs; [
        stdenv.cc.cc.lib
        zlib
      ];
    };
    nm-applet = {
      enable = true;
      indicator = true;
    };
    noisetorch.enable = true;
    steam = {
      enable = true;
      gamescopeSession = {
        enable = true;
        args = [
          "--prefer-vk-device 1002:7550" # rx9070xt `lspci -nn | grep -E 'VGA'`
          "--force-grab-cursor"
          "--expose-wayland"
          "--adaptive-sync" # vrr or pin to 60 via "--nested-refresh 60"
          "--mouse-sensitivity 4"
          "--cursor-scale-height 1080"
          "--force-windows-fullscreen"
          "--output-width 3840"
          "--output-height 2160"
          # HDR in the Remote Play stream needs the patched gamescope in overlays/gamescope.nix
          # https://github.com/ValveSoftware/gamescope/issues/2126
          "--hdr-enabled"
        ];

      };
      remotePlay.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
    };
    thunar.enable = true;
  };

  security = {
    rtkit.enable = true;
    sudo.extraConfig = ''
      Defaults timestamp_timeout=1440
    '';
    # Kolide's Linux agent reads the system CA bundle through osquery's `certificates`
    # table, which parses OpenSSL `TRUSTED CERTIFICATE` blocks as ordinary trusted
    # roots and ignores their "Rejected for" flags. The default NixOS bundle keeps
    # blocklisted roots in that form, so Kolide still reports them as trusted.
    # useCompatibleBundle installs the plain-PEM bundle, which omits them entirely.
    # Verify with Kolide's own osqueryd (should print 0 for blocked_seen):
    #
    #   /var/kolide-k2/k2device.kolide.com/updates/osqueryd/*/osqueryd -S \
    #     --database_path /tmp/osq-check --disable_logging --disable_events --disable_extensions \
    #     "select count(*) total,
    #             sum(common_name like '%AAA Certificate%'
    #              or common_name like 'emSign ECC Root CA - G3'
    #              or common_name like 'emSign Root CA - C1'
    #              or common_name like 'emSign ECC Root CA - C3') blocked_seen
    #      from certificates where path = '/etc/ssl/certs/ca-certificates.crt';"
    pki.useCompatibleBundle = pkgs.throwAfterDate "2026-12-1" true;
  };

  services = {
    auto-cpufreq = {
      enable = false;
      settings = {
        battery = {
          governor = "powersave";
          turbo = "never";
        };
        charger = {
          governor = "performance";
          turbo = "auto";
        };
      };
    };
    automatic-timezoned.enable = true;
    avahi = {
      enable = true;
      nssmdns4 = true;
      publish.enable = true;
      publish.userServices = true;
    };
    blueman.enable = true;
    dbus.enable = true;
    # TODO: enroll fingerprint button/yubikey?
    envfs.enable = true;
    fwupd.enable = true;
    geoclue2 = {
      enable = true;
      enableDemoAgent = true;
    };
    gnome.gnome-keyring.enable = true;
    gvfs.enable = true;
    hardware.bolt.enable = true;
    # enabled by programs.hyprlock, but there's no hypridle.conf so it crash-loops at login
    hypridle.enable = lib.mkForce false;
    libinput = {
      enable = true;
      touchpad = {
        disableWhileTyping = true;
        accelSpeed = "0.0";
      };
    };
    logind.settings.Login = {
      HandlePowerKey = "ignore";
      HandleLidSwitch = "suspend-then-hibernate";
    };
    mozillavpn.enable = true;
    nixseparatedebuginfod2.enable = true;
    openssh = {
      enable = true;
      # key-only: port 22 stays open on every interface (openFirewall default)
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };
    # only takes effect on hosts that enable tailscale; lets peers connect
    # directly (UDP 41641) instead of falling back to DERP relays
    tailscale.openFirewall = true;
    openvpn = {
      servers = {
        express-vpn-uk = {
          autoStart = false;
          config = ''
            config /home/james/vpn/my_expressvpn_uk_-_east_london_udp.ovpn

            auth-user-pass /home/james/vpn/my_expressvpn_uk_-_east_london_udp.conf

            script-security 2
            up ${pkgs.update-systemd-resolved}/libexec/openvpn/update-systemd-resolved
            up-restart
            down ${pkgs.update-systemd-resolved}/libexec/openvpn/update-systemd-resolved
            down-pre
          '';
        };
        express-vpn-us = {
          autoStart = false;
          config = ''
            config /home/james/vpn/my_expressvpn_usa_-_new_jersey_-_3_udp.ovpn

            auth-user-pass /home/james/vpn/my_expressvpn_usa_-_new_jersey_-_3_udp.conf

            script-security 2
            up ${pkgs.update-systemd-resolved}/libexec/openvpn/update-systemd-resolved
            up-restart
            down ${pkgs.update-systemd-resolved}/libexec/openvpn/update-systemd-resolved
            down-pre
          '';
        };
      };
    };
    pipewire = {
      enable = true;
      wireplumber.enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      extraConfig.pipewire = {
        "92-raop-discover.conf" = {
          "context.modules" = [
            {
              name = "libpipewire-module-raop-discover";
            }
          ];
        };
      };
    };
    printing = {
      enable = true;
      browsing = true;
      drivers = [ ];
    };
    resolved = {
      enable = true;
      # Opportunistic rather than strict: strict breaks captive portals and
      # plain-DNS per-link servers (tailscale MagicDNS, openvpn-pushed DNS).
      settings.Resolve.DNSOverTLS = "opportunistic";
      # mDNS is provided by avahi
      # settings = {
      #   MulticastDNS = "no";
      # };
    };
    switcherooControl.enable = true;
    tumbler.enable = true;
    tzupdate.enable = true;
    udev = {
      packages = [
        pkgs.probe-rs-tools
      ];
      # https://yulistic.gitlab.io/2017/12/linux-keymapping-with-udev-hwdb
      # https://wiki.archlinux.org/title/map_scancodes_to_keycodes
      # (trailing newline between rules & all-caps in ids are needed)
      extraHwdb = "";
      extraRules = ''
        ATTRS{idVendor}=="239a", ATTRS{idProduct}=="8087", TAG+="uaccess"

        ATTRS{idVendor}=="239a", ENV{ID_MM_DEVICE_IGNORE}="1"
        SUBSYSTEM=="usb", ATTRS{idVendor}=="239a", MODE="0666"
        SUBSYSTEM=="tty", ATTRS{idVendor}=="239a", MODE="0666"

        # PS4 compat
        # This rule is needed for basic functionality of the controller in Steam and keyboard/mouse emulation
        SUBSYSTEM=="usb", ATTRS{idVendor}=="28de", MODE="0666"
        # This rule is necessary for gamepad emulation
        KERNEL=="uinput", MODE="0660", GROUP="users", OPTIONS+="static_node=uinput"
        # Valve HID devices over USB hidraw
        KERNEL=="hidraw*", ATTRS{idVendor}=="28de", MODE="0666"
        # Valve HID devices over bluetooth hidraw
        KERNEL=="hidraw*", KERNELS=="*28DE:*", MODE="0666"
        # DualShock 4 over USB hidraw
        KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="05c4", MODE="0666"
        # DualShock 4 wireless adapter over USB hidraw
        KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="0ba0", MODE="0666"
        # DualShock 4 Slim over USB hidraw
        KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="09cc", MODE="0666"
        # DualShock 4 over bluetooth hidraw
        KERNEL=="hidraw*", KERNELS=="*054C:05C4*", MODE="0666"
        # DualShock 4 Slim over bluetooth hidraw
        KERNEL=="hidraw*", KERNELS=="*054C:09CC*", MODE="0666"

        # This rules are based on the udev rules from the OpenOCD project, with unsupported probes removed.
        # See http://openocd.org/ for more details.

        # SEGGER J-Link mini
        ATTRS{idVendor}=="1366", ATTRS{idProduct}=="0101", MODE="0666", TAG+="uaccess", GROUP="users"

        # ZSA Voyager
        # Rules for Oryx web flashing and live training
        KERNEL=="hidraw*", ATTRS{idVendor}=="3297", MODE="0664", GROUP="users"

        # Keymapp Flashing rules for the Voyager
        SUBSYSTEMS=="usb", ATTRS{idVendor}=="3297", MODE:="0666", SYMLINK+="ignition_dfu"

        # Rules for mapping GPUs
        # > udevadm info --attribute-walk --name /dev/dri/by-path/pci-0002:c1:00.0-card
        # TODO: move to lunar-fwk
        KERNEL=="card*", KERNELS=="0000:07:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-rx9070xt"
        KERNEL=="card*", KERNELS=="0000:c1:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x15bf", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-igpu"
        KERNEL=="renderD*", KERNELS=="0000:c1:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x15bf", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-igpu-render"
        # TODO: move to fwk
        KERNEL=="card*", KERNELS=="0000:07:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-rx9070xt"
        KERNEL=="card*", KERNELS=="0000:69:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x15bf", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-igpu"
        KERNEL=="renderD*", KERNELS=="0000:69:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x15bf", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-igpu-render"
        # TODO: move to nuc
        KERNEL=="card*", KERNELS=="0000:00:02.0", SUBSYSTEM=="drm", SUBSYSTEMS=="pci", SYMLINK+="dri/nuc-intel-igpu"
        KERNEL=="card*", KERNELS=="0000:03:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-rx9070xt"
        KERNEL=="renderD*", KERNELS=="0000:03:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x7550", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-rx9070xt-render"
        # TODO: move to hm90
        KERNEL=="card*", KERNELS=="0000:03:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x731f", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-5700xt"
        KERNEL=="renderD*", KERNELS=="0000:03:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x731f", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-5700xt-render"
        KERNEL=="card*", KERNELS=="0000:08:00.0", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x1636", DRIVERS=="amdgpu", SUBSYSTEMS=="pci", SYMLINK+="dri/amd-igpu"
      '';
    };
    xserver = {
      enable = true;
      exportConfiguration = true;
      serverLayoutSection = ''
        Option "StandbyTime" "0"
        Option "SuspendTime" "0"
        Option "OffTime"     "0"
      '';
    };
    xremap = {
      enable = true;
      debug = false;
      watch = true;
      serviceMode = "user";
      userName = "james";
      withWlroots = true;
      config.modmap = [
        {
          name = "ctrl=caps_lock";
          device.only = [ "AT Translated Set 2 keyboard" ];
          remap = {
            "CapsLock" = {
              held = "Ctrl_L";
              alone = "Esc";
              aloneTimeout = 500;
            };
          };
        }
        {
          name = "swap alt_l / meta_l";
          device.only = [ "AT Translated Set 2 keyboard" ];
          application.not = [
            ".gamescope-wrapped"
            "gamescope"
            "streaming_client" # steam remote play
            "com.moonlight_stream.Moonlight"
          ];
          remap = {
            "KEY_LEFTMETA" = "KEY_LEFTALT";
          };
        }
        {
          name = "swap meta_l / alt_l";
          device.only = [ "AT Translated Set 2 keyboard" ];
          application.not = [
            ".gamescope-wrapped"
            "gamescope"
            "streaming_client" # steam remote play
            "com.moonlight_stream.Moonlight"
          ];
          remap = {
            "KEY_LEFTALT" = "KEY_LEFTMETA";
          };
        }
        {
          name = "swap alt_l / meta_l";
          # this is configured on the kbd itself
          device.only = [ "ZSA Technology Labs Voyager" ];
          application.only = [
            ".gamescope-wrapped"
            "gamescope"
            "dota2"
            "streaming_client" # steam remote play
            "com.moonlight_stream.Moonlight"
          ];
          remap = {
            "KEY_LEFTMETA" = "KEY_LEFTALT";
          };
        }
        {
          name = "swap meta_l / alt_l";
          # this is configured on the kbd itself
          device.only = [ "ZSA Technology Labs Voyager" ];
          application.only = [
            ".gamescope-wrapped"
            "gamescope"
            "dota2"
            "streaming_client" # steam remote play
            "com.moonlight_stream.Moonlight"
          ];
          remap = {
            "KEY_LEFTALT" = "KEY_LEFTMETA";
          };
        }
        {
          name = "swap alt_l / meta_l";
          # reswap the bindings back for the underlying RDP host
          # Sunshine < 2026.9 named its virtual keyboard "Keyboard passthrough";
          # the libvirtualhid backend calls it "libvirtualhid Keyboard"
          device.only = [
            "Keyboard passthrough"
            "libvirtualhid Keyboard"
          ];
          remap = {
            "KEY_LEFTMETA" = "KEY_LEFTALT";
          };
        }
        {
          name = "swap meta_l / alt_l";
          # reswap the bindings back for the underlying RDP host
          # Sunshine < 2026.9 named its virtual keyboard "Keyboard passthrough";
          # the libvirtualhid backend calls it "libvirtualhid Keyboard"
          device.only = [
            "Keyboard passthrough"
            "libvirtualhid Keyboard"
          ];
          remap = {
            "KEY_LEFTALT" = "KEY_LEFTMETA";
          };
        }
      ];
    };
  };

  # https://github.com/NixOS/nixpkgs/issues/180175
  systemd.services.NetworkManager-wait-online.enable = false;

  # time.timeZone = "Europe/London";

  users.groups.plugdev = { };

  users.extraUsers.james = {
    createHome = true;
    homeMode = "751";
    extraGroups = [
      "wheel"
      "users"
      "video"
      "audio"
      "networkmanager"
      "dialout"
      "emby-server"
      "plugdev"
    ];
    group = "users";
    home = "/home/james";
    linger = true; # to allow user systemd services & rootless docker services to persist
    isNormalUser = true;
    uid = 1000;
    openssh.authorizedKeys.keys = with pkgs.sshPublicKeys; [
      hm90_james
      fwk_james
      lunar-fwk_james
    ];
  };

  xdg = {
    mime.defaultApplications = {
      "text/html" = "brave-browser.desktop";
      "x-scheme-handler/http" = "brave-browser.desktop";
      "x-scheme-handler/https" = "brave-browser.desktop";
      "x-scheme-handler/about" = "brave-browser.desktop";
      "x-scheme-handler/unknown" = "brave-browser.desktop";
      "image/jpeg" = [ "feh.desktop" ];
      "image/png" = [ "feh.desktop" ];
      "image/gif" = [ "feh.desktop" ];
      "image/webp" = [ "feh.desktop" ];
      "image/heic" = [ "feh.desktop" ];
      "image/heif" = [ "feh.desktop" ];
      "image/heic-sequence" = [ "feh.desktop" ];
      "image/heif-sequence" = [ "feh.desktop" ];
    };
  };

  environment.sessionVariables = {
    TERM = "xterm";
    EDITOR = "nvim";
    # hyprland/wayland
    NIXOS_OZONE_WL = "1";
    # eGPU
    AQ_DRM_DEVICES = "/dev/dri/amd-rx9070xt:/dev/dri/amd-5700xt:/dev/dri/amd-igpu:/dev/dri/nuc-intel-igpu";
    # hyprcursors, also run (for consistent cursor theme/size across apps):
    #   dconf write /org/gnome/desktop/interface/cursor-theme "'catppuccin-mocha-mauve-cursors'"
    #   dconf write /org/gnome/desktop/interface/cursor-size 30
    HYPRCURSOR_THEME = "catppuccin-mocha-mauve-cursors";
    HYPRCURSOR_SIZE = 30;
    XCURSOR_THEME = "catppuccin-mocha-mauve-cursors";
    XCURSOR_SIZE = 48; # in pixels: monitor scaling * logical = 1.6 * 30 = 48;
    # fcitx
    QT_IM_MODULE = "fcitx";
  };

  system.stateVersion = "25.05";
}
