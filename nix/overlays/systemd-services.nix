self: super:

with self.pkgs; {
  tailscaleAfter = lib.mkAfter [
    "tailscaled.service"
  ];
  tailscaleRequires = lib.mkAfter [
    "tailscaled.service"
  ];
  tailscaleWantedBy = lib.mkAfter [
    "network-online.target"
  ];
  # Daily check of every digest-pinned container image against its upstream
  # :latest. Logs a warning per outdated image and fails the unit, so it shows in
  # `systemctl --failed`; see `journalctl -u container-digest-check`.
  # Images on a floating tag (e.g. lidarr:nightly) are skipped.
  # Takes config.virtualisation.oci-containers.containers; returns the unit
  # definitions for systemd.services / systemd.timers.
  containerDigestCheck =
    containers:
    let
      # "<container> <image>" per line
      containerImages = lib.concatStrings (
        lib.mapAttrsToList (name: c: "${name} ${c.image}\n") containers
      );
      script = writeShellApplication {
        name = "container-digest-check";
        runtimeInputs = [
          skopeo
          jq
          coreutils
        ];
        # <N> prefixes set the journal priority (3 = err, 4 = warning, 6 = info)
        text = ''
        tmp=$(mktemp)
        trap 'rm -f "$tmp"' EXIT
        status=0
        while read -r name image; do
          [[ $image == *@sha256:* ]] || continue # floating tag, nothing to compare
          pinned=''${image##*@}
          ref=''${image%@*}
          # strip a tag (only from the last path component: a registry may have a :port)
          last=''${ref##*/}
          if [[ $last == *:* ]]; then repo=''${ref%:*}; else repo=$ref; fi

          # --raw gives the exact manifest bytes, whose sha256 is the tag's digest
          if ! skopeo inspect --raw "docker://$repo:latest" >"$tmp"; then
            echo "<3>$name: could not fetch $repo:latest"
            status=1
            continue
          fi
          upstream=sha256:$(sha256sum "$tmp" | cut -d' ' -f1)

          # up to date if the pin is the index digest or one of its per-arch manifests
          if [[ $pinned == "$upstream" ]] \
            || jq -e --arg d "$pinned" '[.manifests[]?.digest] | index($d)' "$tmp" >/dev/null; then
            echo "<6>$name: up to date ($pinned)"
          else
            echo "<4>$name: update available: pinned $pinned, $repo:latest is $upstream"
            status=1
          fi
        done <<'EOF'
        ${containerImages}EOF
        exit "$status"
        '';
      };
    in
    {
      service = {
        description = "Check pinned container image digests against upstream :latest";
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        environment.HOME = "/tmp";
        serviceConfig = {
          Type = "oneshot";
          DynamicUser = true;
          PrivateTmp = true;
          ExecStart = lib.getExe script;
        };
      };
      timer = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "daily";
          RandomizedDelaySec = "1h";
          Persistent = true;
        };
      };
    };
  systemd-services = {
    services = {
      harmonia.after = pkgs.tailscaleAfter;
      harmonia.wantedBy = pkgs.tailscaleWantedBy;
      harmonia.requires = pkgs.tailscaleRequires;
      # The hardened service's RestrictAddressFamilies is breaking the tailscale lookup (via AF_NETLINK)
      # https://github.com/NixOS/nixpkgs/blob/nixos-25.05/nixos/modules/services/networking/harmonia.nix#L112
      harmonia.serviceConfig.RestrictAddressFamilies = lib.mkForce "AF_UNIX AF_INET AF_INET6 AF_NETLINK";
      harmonia.serviceConfig.PrivateNetwork = lib.mkForce false;
      harmonia.serviceConfig.IPAddressDeny = lib.mkForce "";

      syncthing.after = pkgs.tailscaleAfter;
      syncthing.wantedBy = pkgs.tailscaleWantedBy;
      syncthing.requires = pkgs.tailscaleRequires;

      # syncthing-init curls the GUI on the tailscale 100.x address. Until
      # tailscaled has assigned that address the kernel routes it out the
      # default route (ip_nonlocal_bind only helps the listener), so offline
      # the curl can never succeed. Keep the oneshot out of multi-user.target so
      # it cannot hold up graphical.target/login, and retry it in the background
      # until it succeeds, like harmonia/sunshine.
      syncthing-init.wantedBy = lib.mkForce [ "syncthing.service" ];
      syncthing-init.serviceConfig.TimeoutStartSec = 60;
      syncthing-init.serviceConfig.Restart = "on-failure";
      syncthing-init.serviceConfig.RestartSec = 30;
      syncthing-init.unitConfig.StartLimitIntervalSec = 0;
    };
    sockets = {
      harmonia.socketConfig.FreeBind = true;
    };
    timers = { };
    user = { };
  };
}
