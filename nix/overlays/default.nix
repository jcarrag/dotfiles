self: super:

with super.lib;
let
  overlays = [
    (self: super: {
      brave = super.brave.override {
        commandLineArgs = "--enable-wayland-ime --password-store=basic";
      };

      checkOverlayObsolete =
        upstreamPkg: targetVersion: overlaidPkg:
        if builtins.compareVersions upstreamPkg.version targetVersion >= 0 then
          throw ''
            Overlay obsolete: Upstream ${
              upstreamPkg.pname or upstreamPkg.name
            } has been updated to ${upstreamPkg.version}.
            It is now >= your target version of ${targetVersion}. 
            You can safely remove this overlay!
          ''
        else
          overlaidPkg;

      throwAfterDate =
        expiryDate: value:
        let
          today = readFile "${super.runCommand "timestamp" { env.when = self._self.lastModified; } ''
            echo -n `date -d @$when +%Y-%m-%d` > $out
          ''}";
        in
        if today >= expiryDate then
          throw "This value expired on ${expiryDate}. Go fix or remove it!"
        else
          value;
    })
  ]
  ++ map import [
    ./aoe2de.nix
    ./anki.nix
    ./asciichart.nix
    ./calibre-web.nix
    ./kavita.nix
    ./emby-server.nix
    ./immich-upload-google-takeout.nix
    ./feather-font/feather-font.nix
    ./ferdi.nix
    ./frigate.nix
    ./gamescope.nix
    ./readeck.nix
    ./rscls.nix
    ./scripts.nix
    ./sunsetr.nix
    ./suwayomi-server.nix
    ./systemd-services.nix
    ./taffybar
    ./tmate.nix
    ./virtualbox.nix
    ./xmonad
  ];
in
foldr (x: y: composeExtensions x y) (self: super: { }) overlays self super
