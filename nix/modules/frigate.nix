{
  pkgs,
  lib,
  config,
  ...
}:

{
  environment.systemPackages = [
    pkgs.mergerfs
  ];

  services = {
    chrony = {
      enable = true;
      # Allow devices on the camera subnet to query this NTP server
      extraConfig = ''
        allow 192.168.1.0/24
      '';
    };
    dnsmasq = {
      enable = true;
      settings = {
        port = 0; # disable DNS (to prevent :53 conflict with resolved)
        interface = [
          "enp6s0" # label: 2.5G LAN (vs. label: 🖧 )
        ];
        bind-interfaces = true;
        dhcp-range = [
          "192.168.1.100,192.168.1.200,12h" # default dahua address is 192.168.1.108
        ];
        dhcp-option = [
          # "3,192.168.1.1" # Gateway (commented to deny the camera internet access)
          # NTP - scoped to the camera NIC so other dnsmasq subnets (e.g. qnap0)
          # aren't told to use an address they can't reach
          "tag:enp6s0,42,192.168.1.1"
        ];
        dhcp-host = [
          # to access the webui: ssh -L 8080:192.168.1.2:80 hm90
          "fc:5f:49:41:9b:4e,192.168.1.2,front_porch_cam,infinite"
        ];
      };
    };
  };
  networking = {
    # The camera is untrusted IoT: only DHCP + NTP from it. Frigate pulls RTSP
    # from the camera (outbound), so nothing else needs to be open here.
    firewall.interfaces.enp6s0.allowedUDPPorts = [
      67 # DHCP (dnsmasq; its module doesn't open the firewall itself)
      123 # NTP
    ];
    interfaces.enp6s0 = {
      ipv4.addresses = [
        {
          address = "192.168.1.1";
          prefixLength = 24;
        }
      ];
    };
  };

  # setup hardware
  hardware.coral.usb.enable = true;
  fileSystems."/var/lib/frigate/recordings" = {
    depends = [
      "/mnt/256GBssd"
      "/mnt/1TBsandisk"
      "/mnt/600GBssd"
    ];
    device = "/mnt/256GBssd:/mnt/1TBsandisk:/mnt/600GBssd";
    fsType = "mergerfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
      "defaults"
      "fsname=mergerfs-frigate-recordings"
      # mergerfs refuses to create files on a branch with less than minfreespace
      # free, but statvfs on the pool still reports that reserve as free space.
      # At the 4G default, all 3 branches park at 4G free and every write fails
      # with ENOSPC while frigate's storage maintainer sees 3*4G=12G free, decides
      # there is over an hour of headroom, and never runs a cleanup. Frigate only
      # cleans up below ~1h of recording (~5GB), so keep 3*minfreespace under that
      # to guarantee frigate reclaims space before mergerfs starts rejecting writes.
      "minfreespace=1G"
      # on ENOSPC mid-write, relocate the file to the branch with the most free
      # space and retry rather than failing the write
      "moveonenospc=mfs"
      # default epmfs only considers branches where the parent dir already exists,
      # which fills branches unevenly; mfs always picks the emptiest branch
      "category.create=mfs"
    ];
  };
  systemd.tmpfiles.rules = [
    "z /var/lib/frigate 0755 frigate frigate"
  ];
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    80 # frigate nginx
    1935 # go2rtc RTMP ingest (iphone)
  ];

  # Separate service on NixOS (frigate's own `go2rtc:` section is ignored).
  # Accepts an RTMP push from my phone (rtmp://hm90.tail7f031.ts.net:1935/iphone)
  # and restreams it over RTSP for frigate. No publish auth, so RTMP binds to
  # the tailscale address only (ip_nonlocal_bind above covers boot ordering).
  services.go2rtc = {
    enable = true;
    settings = {
      # frigate's ffmpeg re-polls the iphone stream every ~2s while the phone
      # isn't pushing, and each attempt logs a WRN from the rtsp module
      # ("streams: unknown error"). Real failures are still logged at ERR.
      log.rtsp = "error";
      api.listen = "127.0.0.1:1984"; # frigate's nginx proxies to this
      rtsp.listen = "127.0.0.1:8554";
      rtmp.listen = "100.65.97.33:1935";
      webrtc.listen = "100.65.97.33:8555";
      streams = {
        # empty source = push-only stream; RTMP app name = stream name
        iphone = [ ];
      };
    };
  };
  # drop the frigate module's unused (pre-0.13) nginx-rtmp server on :1935
  services.nginx.appendConfig = lib.mkForce "";

  # nginx lacks permission to read the recordings directory otherwise
  users.extraUsers.frigate.extraGroups = [ "nginx" ];
  users.extraUsers.nginx.extraGroups = [ "frigate" ];

  # configure frigate
  services.frigate = {
    enable = true;
    hostname = "frigate.carragher.dev";
    settings = {
      environment_vars = {
        LIBVA_DRIVER_NAME = "radeonsi";
      };
      auth = {
        session_length = 2700000; # ~1 month
        refresh_time = 2700000; # ~1 month
        failed_login_rate_limit = "1/second;5/minute;20/hour";
        # read-only, listed cameras only (admin/viewer see all); assign in Settings > Users
        roles = {
          household = [ "front_porch_cam" ];
        };
      };
      ffmpeg = {
        hwaccel_args = "preset-vaapi";
      };
      # iphone is usually offline; mute the per-retry "ffmpeg crashed" spam.
      # frigate.video.<camera> needs the patch in ../overlays/frigate.nix.
      # Raise back to error when debugging the stream.
      logger.logs = {
        "watchdog.iphone" = "critical";
        "ffmpeg.iphone.detect" = "critical";
        "frigate.video.iphone" = "critical";
      };
      detectors.coral = {
        type = "edgetpu";
        device = "usb";
      };
      semantic_search = {
        enabled = true;
        model_size = "large";
      };
      objects = {
        track = [
          "person"
          "car"
          "dog"
          "cat"
        ];
      };
      notifications = {
        enabled = true;
        email = "james@carragher.dev";
        cooldown = 10;
      };
      lpr = {
        enabled = true;
        min_area = 4000;
        match_distance = 2;
        known_plates = {
          "@frigate_number_plates@" = [ ];
        };
      };
      # TODO this needs nethogs, which isn't packaged, and adding it to environment.systemPackages doesn't work
      # telemetry.stats.network_bandwidth = true;
      record = {
        enabled = true;
        # Retention must be the constraint that bounds disk usage, NOT frigate's
        # out-of-space cleanup: that cleanup compares statvfs free space against 1h
        # of bandwidth, and on a mergerfs pool the per-branch minfreespace reserve
        # makes the pool look non-full even when writes are already failing. Size
        # these so steady-state usage leaves real headroom on the 1.85TB pool.
        #
        # 9d/30d previously requested ~1.79TB against a 1.85TB pool -> permanently
        # wedged at 100% full. 7d/21d gives ~1.3TB, leaving ~25% headroom for the
        # bitrate variance that comes with scene activity.
        continuous = {
          # ~5GB/h * 24h * 7d * 1 camera -> 840 GB
          days = 7;
        };
        # 14 days beyond the continuous window, motion segments only -> ~480 GB
        alerts = {
          retain = {
            days = 21;
            mode = "motion";
          };
        };
        detections = {
          retain = {
            days = 21;
            mode = "motion";
          };
        };
        # Retention only deletes files that have a row in the recordings table, so
        # anything orphaned (db rebuilt, files moved between branches, unclean
        # shutdown) is never reclaimed and silently eats the pool. This reconciles
        # both directions -- db rows with no file, and files with no db row -- fully
        # on startup, then over the last 36h daily at 03:00.
        sync_recordings = true;
      };
      # Snapshots save to /var/lib/frigate/clips on the root filesystem (not on the
      # mergerfs recordings pool)
      snapshots = {
        enabled = true;
        # unannotated copy written alongside the boxed one -- overlays land on top
        # of whatever you are trying to read
        clean_copy = true;
        bounding_box = true;
        timestamp = false;
        # keep the whole frame; cropping to the object throws away the context
        # needed to tell what actually happeneg
        crop = false;
        quality = 95;
        retain = {
          default = 30;
          objects = {
            car = 60;
          };
        };
      };
      camera_groups = {
        front = {
          cameras = [
            "front_porch_cam"
          ];
          icon = "LuCar";
          order = 0;
        };
        phone = {
          cameras = [
            "iphone"
          ];
          icon = "LuSmartphone";
          order = 1;
        };
      };
      # TODO replace hostname & ip with cameras' final locations (also set on cameras)
      # TODO configure new cameras' encoding:
      #   - http://192.168.1.108/#/index/camera/imgset
      #   - https://docs.frigate.video/frigate/camera_setup/#example-camera-configuration
      cameras = {
        # hostname: 9H0F184PAG0D108, ip: 192.168.1.2
        # $ ssh -L 8080:192.168.1.2:80 hm90
        front_porch_cam = {
          detect = {
            enabled = true;
            width = 1280;
            height = 720;
            fps = 5;
          };
          ffmpeg.inputs = [
            {
              # subtype=0 for higher resolution stream
              path = "rtsp://frigate:U9W4pCfYZdHE@192.168.1.2:554/cam/realmonitor?channel=1&subtype=0&unicast=true";
              roles = [
                "record"
              ];
            }
            {
              # subtype=1 for lower resolution stream
              path = "rtsp://frigate:U9W4pCfYZdHE@192.168.1.2:554/cam/realmonitor?channel=1&subtype=1&unicast=true";
              roles = [
                "detect"
              ];
            }
          ];
          motion.mask = [
            # timestamp overlay
            "0.55,0.034,0.551,0.088,0.957,0.088,0.956,0.034"
            # top
            "0.148,0,0.14,0.069,0.161,0.101,0.189,0.131,0.218,0.139,0.248,0.154,0.3,0.139,0.332,0.136,0.362,0.131,0.387,0.127,0.421,0.116,0.446,0.107,0.467,0.104,0.497,0.107,0.54,0.097,0.573,0.106,0.612,0.094,0.659,0.104,0.72,0.103,0.728,0.147,0.728,0.186,0.789,0.208,0.85,0.215,0.918,0.21,0.955,0"
            # left
            "0,0,0.041,0.086,0.05,0.024,0.075,0.036,0.078,0.074,0.085,0.091,0.102,0.131,0.107,0.162,0.109,0.186,0.105,0.21,0.09,0.249,0.085,0.276,0.021,0.307,0,0.278"
            # bottom left
            "0,0.765,0.037,0.778,0.057,0.816,0.062,0.868,0.08,0.896,0.081,0.929,0.096,0.962,0.08,1,0,1"
            # bottom right
            "0.975,1,0.978,0.9,1,0.86,1,1"
            # road
            "0.068,0.193,0.202,0.119,0.19,0.174,0.139,0.206,0.144,0.331,0.116,0.375,0.11,0.228"
          ];
          webui_url = "http://192.168.1.2";
        };
        # Intermittent RTMP push from my phone via go2rtc (above).
        iphone = {
          enabled = true;
          # detect role/resolution are mandatory even with detection off;
          # match the phone's stream (1080p portrait)
          detect = {
            enabled = false;
            width = 1080;
            height = 1920;
            fps = 5;
          };
          ffmpeg = {
            inputs = [
              {
                path = "rtsp://127.0.0.1:8554/iphone";
                input_args = "preset-rtsp-restream";
                roles = [
                  "detect"
                  "record"
                ];
              }
            ];
            # worst-case delay before a new broadcast appears (watchdog poll)
            retry_interval = 2;
          };
          live.streams = {
            iphone = "iphone";
          };
        };
      };
    };
  };

  # Frigate can wedge without exiting: when the Coral drops off USB the
  # watchdog fails to reload the detector, then tries to restart Frigate by
  # terminating PID 1 (it assumes it is the container's init). On NixOS that
  # raises psutil.NoSuchProcess, the watchdog thread dies, and the service sits
  # "active (running)" with a dead detector: skipped_fps == camera_fps,
  # detection_fps == 0, no live view, recording maintainer discarding segments.
  # Restart=on-failure never fires because nothing exits. Poll the internal
  # stats API and restart the unit after a few consecutive unhealthy readings.
  systemd.services.frigate-healthcheck = {
    description = "Restart frigate when its detector has silently died";
    after = [ "frigate.service" ];
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "frigate-healthcheck";
      RuntimeDirectoryPreserve = true;
      LoadCredential = [
        "pushover_user:${config.age.secrets.pushover_user.path}"
        "pushover_api_key:${config.age.secrets.pushover_api_key.path}"
      ];
      ExecStart = lib.getExe (
        pkgs.writers.writePython3Bin "frigate-healthcheck" { flakeIgnore = [ "E302" "E305" "E501" ]; } ''
          import json
          import os
          import subprocess
          import sys
          import urllib.parse
          import urllib.request

          # Consecutive unhealthy checks before restarting (checks run every 2min)
          STRIKES = 3
          # Leave a freshly started frigate alone while cameras and models spin up
          STARTUP_GRACE_S = 300
          STATE = "/run/frigate-healthcheck/strikes"
          # Restarts issued without a healthy reading in between. Hits 2 when the
          # first restart did not fix things, which is when a human needs telling.
          RESTARTS = "/run/frigate-healthcheck/restarts"

          def log(msg):
              print(msg, flush=True)

          def systemctl(*args):
              return subprocess.run(["systemctl", *args], capture_output=True, text=True)

          def counter_get(path):
              try:
                  with open(path) as f:
                      return int(f.read().strip() or 0)
              except (FileNotFoundError, ValueError):
                  return 0

          def counter_set(path, n):
              with open(path, "w") as f:
                  f.write(str(n))

          def strikes_get():
              return counter_get(STATE)

          def strikes_set(n):
              counter_set(STATE, n)

          def credential(name):
              with open(os.path.join(os.environ["CREDENTIALS_DIRECTORY"], name)) as f:
                  return f.read().strip()

          def pushover(title, message):
              try:
                  data = urllib.parse.urlencode({
                      "token": credential("pushover_api_key"),
                      "user": credential("pushover_user"),
                      "title": title,
                      "message": message,
                      "priority": 1,
                  }).encode()
                  req = urllib.request.Request("https://api.pushover.net/1/messages.json", data=data)
                  with urllib.request.urlopen(req, timeout=15) as resp:
                      resp.read()
                  log(f"sent pushover: {title}")
              except Exception as e:  # noqa: BLE001
                  log(f"failed to send pushover: {e}")

          def frigate_uptime_s():
              out = systemctl("show", "frigate", "-p", "ActiveEnterTimestampMonotonic", "--value").stdout.strip()
              with open("/proc/uptime") as f:
                  now = float(f.read().split()[0])
              return now - int(out or 0) / 1e6

          def unhealthy_reasons(stats):
              reasons = []
              for name, det in stats.get("detectors", {}).items():
                  pid = det.get("pid")
                  if not pid or not os.path.exists(f"/proc/{pid}"):
                      reasons.append(f"detector {name} process {pid} is not running")
              for name, cam in stats.get("cameras", {}).items():
                  if not cam.get("detection_enabled", True):
                      continue
                  camera_fps = cam.get("camera_fps", 0)
                  process_fps = cam.get("process_fps", 0)
                  skipped_fps = cam.get("skipped_fps", 0)
                  # frames arrive but (almost) all are dropped before processing
                  if camera_fps >= 1 and process_fps < 0.5 and skipped_fps >= camera_fps * 0.8:
                      reasons.append(f"camera {name}: camera_fps={camera_fps} process_fps={process_fps} skipped_fps={skipped_fps}")
              return reasons

          def main():
              if systemctl("is-active", "--quiet", "frigate").returncode != 0:
                  log("frigate is not active; nothing to check")
                  strikes_set(0)
                  return
              uptime = frigate_uptime_s()
              if uptime < STARTUP_GRACE_S:
                  log(f"frigate started {uptime:.0f}s ago; within startup grace")
                  strikes_set(0)
                  return
              # Port 5001 is the internal API behind nginx; the proxy normally sets
              # these headers after its /auth subrequest, and frigate trusts them.
              req = urllib.request.Request(
                  "http://127.0.0.1:5001/stats",
                  headers={"remote-user": "anonymous", "remote-role": "admin"},
              )
              try:
                  with urllib.request.urlopen(req, timeout=15) as resp:
                      stats = json.load(resp)
                  reasons = unhealthy_reasons(stats)
              except Exception as e:  # noqa: BLE001
                  reasons = [f"stats API unreachable: {e}"]
              if not reasons:
                  if strikes_get() or counter_get(RESTARTS):
                      log("healthy again; clearing strikes")
                  strikes_set(0)
                  counter_set(RESTARTS, 0)
                  return
              strikes = strikes_get() + 1
              strikes_set(strikes)
              log(f"unhealthy ({strikes}/{STRIKES}): " + "; ".join(reasons))
              if strikes < STRIKES:
                  return
              restarts = counter_get(RESTARTS) + 1
              counter_set(RESTARTS, restarts)
              log(f"restarting frigate (restart {restarts} since last healthy reading)")
              strikes_set(0)
              detail = "\n".join(reasons)
              if restarts == 2:
                  pushover(
                      "Frigate not recovering",
                      f"Restarted frigate on {os.uname().nodename} but it is still unhealthy; restarting again. Check the Coral USB connection.\n\n{detail}",
                  )
              r = systemctl("restart", "frigate")
              if r.returncode != 0:
                  log(f"restart failed: {r.stderr.strip()}")
                  pushover(
                      "Frigate restart failed",
                      f"systemctl restart frigate on {os.uname().nodename} failed:\n{r.stderr.strip()}\n\n{detail}",
                  )
                  sys.exit(1)

          main()
        ''
      );
    };
  };
  systemd.timers.frigate-healthcheck = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitActiveSec = "2min";
      AccuracySec = "30s";
    };
  };

  systemd.services.frigate = {
    # The upstream module only orders frigate after network.target, which is up
    # long before DNS resolves. semantic_search and lpr fetch their models from
    # huggingface on first start, and on a cold boot every fetch fails with
    # "Failed to resolve 'huggingface.co'". Frigate carries on with missing
    # models, the embeddings process never becomes usable, and the tracked
    # object processor blocks on it forever -- detected_frames_queue fills,
    # every captured frame is dropped (skipped_fps == camera_fps), detection_fps
    # goes to 0 and the recording maintainer discards segments it can never
    # associate. Nothing exits, so Restart=on-failure never fires and the
    # service sits "active (running)" while doing nothing.
    #
    # network-online.target alone is not enough here: NetworkManager-wait-online
    # is disabled (see base-configuration.nix), so the target is reached
    # trivially. Gate on tailscale actually holding an address instead -- if
    # tailscaled has talked to the control plane, DNS works. `wants` rather than
    # `requires` so a later tailscale hiccup never takes recording down.
    after = [
      "network-online.target"
      "tailscaled.service"
    ];
    wants = [
      "network-online.target"
      "tailscaled.service"
    ];

    # The recordings pool is `nofail` with a 5s device timeout, and the upstream
    # module only requires /var/lib/frigate (satisfied by /). If the mergerfs
    # pool was late or failed, frigate started anyway and recorded into the bare
    # mountpoint on the root disk, where the files were then hidden once the pool
    # mounted on top (~1TB of them, invisible to du/ncdu). Require the pool
    # itself so frigate refuses to start without it.
    unitConfig.RequiresMountsFor = [ "/var/lib/frigate/recordings" ];

    serviceConfig.ExecStartPre = lib.mkMerge [
      # mkBefore, so this blocks ahead of the module's own ExecStartPre steps.
      # Deliberately unbounded: see the comment above.
      (lib.mkBefore [
        "${pkgs.bash}/bin/bash -c 'until ${pkgs.iproute2}/bin/ip addr show dev tailscale0 | ${pkgs.gnugrep}/bin/grep -q -E \"inet 100(\.[0-9]{1,3}){3}\"; do sleep 5; done'"
      ])

      # not a systemActivation script because frigate.service writes config at start
      (lib.mkAfter [
        (pkgs.writeShellScript "frigate-inject-number-plates" ''
          ${pkgs.gnused}/bin/sed -i \
            -e "/@frigate_number_plates@/{r ${config.age.secrets.frigate_number_plates.path}" \
            -e "d}" \
            /run/frigate/frigate.yml
        '')
      ])
    ];
  };
}
