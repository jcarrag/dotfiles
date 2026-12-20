self: super:

with self.pkgs;
let
  moonlight-qt-pipewire =
    writeScriptBin "moonlight" # bash
      ''
        # moonlight crashes when run as regular user, but works when run as sudo
        # debugged by comparing the difference in runtime env vars, recorded via:
        # for sudo: sudo /nix/store/fg7gdbmxrijkc2g93dx55b4s4bqg200z-moonlight-qt-5.0.1/bin/moonlight & sudo cat /proc/$(pgrep moonlight)/environ --show-nonprinting | tr '^@' '\n' | tr : '\n' > moonlight_sudo_env_vars.txt
        # for user: /nix/store/fg7gdbmxrijkc2g93dx55b4s4bqg200z-moonlight-qt-5.0.1/bin/moonlight & sudo cat /proc/$(pgrep moonlight)/environ --show-nonprinting | tr '^@' '\n' | tr : '\n' > moonlight_james_env_vars.txt
        # there were many QT related env vardifferences, but $QML2_IMPORT_PATH was set for user, but not sudo.
        # unsetting is "fixed" moonlight launching without sudo
        #
        # this has only been an issue since switching to kde, but there seem to be other issues too:
        # https://discourse.nixos.org/t/appimage-run-fails-loading-qt-platform-plugin-xcb/29293/2
        #
        # for reference, these are the log lines when crashing as user:
        #   > /nix/store/fg7gdbmxrijkc2g93dx55b4s4bqg200z-moonlight-qt-5.0.1/bin/moonlight
        #   > 00:00:00 - SDL Info (0): Compiled with SDL 2.30.0
        #   > 00:00:00 - SDL Info (0): Running with SDL 2.30.0
        #   > 00:00:00 - Qt Info: No translation available for "en_GB"
        #   > 00:00:00 - Qt Warning: QQmlApplicationEngine failed to load component
        #   > 00:00:00 - Qt Warning: qrc:/gui/main.qml:47:5: Type ToolTip unavailable
        #   > 00:00:00 - Qt Warning: file:///nix/store/89v0isbf00114gdsp8b25mkx9r7x3z4d-qtquickcontrols2-5.15.12-bin/lib/qt-5.15.12/qml/QtQuick/Controls.2/Material/qmldir: plugin cannot be loaded for module "QtQuick.Controls.Material": Cannot install element 'Material' into protected module 'QtQuick.Controls.Material' version '2'
        unset QML2_IMPORT_PATH

        # as of 28/02/24 without this env var moonlight audio crashes:
        # 00:00:09 - SDL Info (0): Audio packet queue overflow
        # 00:00:09 - SDL Info (0): Audio packet queue overflow
        # ...
        SDL_AUDIODRIVER=pipewire ${unstable.moonlight-qt}/bin/moonlight
      '';
  toggleRotateScreen =
    writeScriptBin "toggleRotateScreen" # bash
      ''
        #!${stdenv.shell}
        #
        # rotate_desktop.sh
        # https://gist.github.com/mildmojo/48e9025070a2ba40795c
        #
        # Rotates modern Linux desktop screen and input devices to match. Handy for
        # convertible notebooks. Call this script from panel launchers, keyboard
        # shortcuts, or touch gesture bindings (xSwipe, touchegg, etc.).
        #
        # Using transformation matrix bits taken from:
        #   https://wiki.ubuntu.com/X/InputCoordinateTransformation
        #

        # Configure these to match your hardware (names taken from `xinput` output).
        TOUCHPAD='DLL09FF:01 06CB:CE39 Touchpad'
        TOUCHSCREEN='Wacom HID 48EE Finger'

        function do_rotate
        {
          ${xrandr}/bin/xrandr --output $1 --rotate $2

          TRANSFORM='Coordinate Transformation Matrix'

          case "$2" in
            normal)
              [ ! -z "$TOUCHPAD" ]    && ${xinput}/bin/xinput set-prop "$TOUCHPAD"    "$TRANSFORM" 1 0 0 0 1 0 0 0 1
              [ ! -z "$TOUCHSCREEN" ] && ${xinput}/bin/xinput set-prop "$TOUCHSCREEN" "$TRANSFORM" 1 0 0 0 1 0 0 0 1
              ;;
            inverted)
              [ ! -z "$TOUCHPAD" ]    && ${xinput}/bin/xinput set-prop "$TOUCHPAD"    "$TRANSFORM" -1 0 1 0 -1 1 0 0 1
              [ ! -z "$TOUCHSCREEN" ] && ${xinput}/bin/xinput set-prop "$TOUCHSCREEN" "$TRANSFORM" -1 0 1 0 -1 1 0 0 1
              ;;
            left)
              [ ! -z "$TOUCHPAD" ]    && ${xinput}/bin/xinput set-prop "$TOUCHPAD"    "$TRANSFORM" 0 -1 1 1 0 0 0 0 1
              [ ! -z "$TOUCHSCREEN" ] && ${xinput}/bin/xinput set-prop "$TOUCHSCREEN" "$TRANSFORM" 0 -1 1 1 0 0 0 0 1
              ;;
            right)
              [ ! -z "$TOUCHPAD" ]    && ${xinput}/bin/xinput set-prop "$TOUCHPAD"    "$TRANSFORM" 0 1 0 -1 0 1 0 0 1
              [ ! -z "$TOUCHSCREEN" ] && ${xinput}/bin/xinput set-prop "$TOUCHSCREEN" "$TRANSFORM" 0 1 0 -1 0 1 0 0 1
              ;;
          esac
        }

        XDISPLAY=`${xrandr}/bin/xrandr --current | grep primary | sed -e 's/ .*//g'`
        XROT=`${xrandr}/bin/xrandr --current --verbose | grep primary | egrep -o ' (normal|left|inverted|right) '`

        if [ "$(head -n1 <<< $XROT)" = " normal " ]; then
          ${xset}/bin/xset s off -dpms
          do_rotate $XDISPLAY "left"
          exit 0
        else
          ${xset}/bin/xset s on +dpms
          do_rotate $XDISPLAY "normal"
          exit 0
        fi
      '';
  # upload a firefox bookmarks export to readeck, labelled by folder
  readeck-import-bookmarks =
    writers.writePython3Bin "readeck-import-bookmarks"
      {
        flakeIgnore = [ "E501" ];
      }
      ''
        """Upload the bookmarks in a Firefox bookmarks export to Readeck, labelled by folder.

        Takes either export Firefox makes (Bookmarks > Manage bookmarks > Import and
        Backup): "Export Bookmarks to HTML..." (.html) or "Backup..." (.json).

        Only the Bookmarks Toolbar is read. Every link inside a folder on it is saved
        to Readeck labelled with its folder path, the way Readeck's own browser-bookmarks
        import labels them: a link in "programming/nixOS" gets the label
        programming/nixOS (the toolbar itself is not part of the label). Where Readeck
        already has a label differing only in case, spaces or underscores, that label is
        used instead, so a folder "reading list" files under an existing reading_list
        label. A link in several folders gets one label for each. Links loose on the
        toolbar, outside any folder, and links in the folders listed in EXCLUDED_FOLDERS
        are left out. Links Readeck already has are skipped, so the same export (or a
        newer one) can be run again safely.

          readeck-import-bookmarks bookmarks.html
          readeck-import-bookmarks --dry-run --folder "reading list" bookmarks.json

        The API token is read from the agenix secret readeck_api_key (see
        modules/secrets.nix), or from $READECK_TOKEN, which takes precedence. Create
        it in Readeck: Settings > API tokens, with bookmark write access.
        """

        import argparse
        import json
        import os
        import re
        import sys
        import urllib.error
        import urllib.request
        from html.parser import HTMLParser
        from urllib.parse import unquote, urlsplit

        DEFAULT_URL = "https://readeck.carragher.dev"
        TOKEN_FILE = "/run/agenix/readeck_api_key"

        # Marks the Bookmarks Toolbar in a folder path (a list of folder names). The
        # JSON backup flags it with "root", the HTML export with an attribute on its <H3>.
        TOOLBAR = object()
        JSON_TOOLBAR_ROOT = "toolbarFolder"
        HTML_TOOLBAR_ATTR = "personal_toolbar_folder"

        # never uploaded: links in a folder of one of these names, at any depth (case,
        # spaces and underscores ignored). A link also filed in another folder is still
        # uploaded from there, with only that folder's label.
        EXCLUDED_FOLDERS = [
            "init",  # browser start-up tabs: mail, calendar, banking
            "Other Bookmarks",
            "vps",
            "daily",
        ]


        class NetscapeBookmarks(HTMLParser):
            """Collect (folder path, url, title) from Firefox's HTML export.

            Folders are <DT><H3>name</H3><DL>...</DL>; links are <DT><A HREF=..>title</A>.
            """

            def __init__(self):
                super().__init__()
                self.path = []  # folder names of the open <DL>s, TOOLBAR, or None for the menu
                self.pending_folder = None  # last <H3> text, claimed by the next <DL>
                self.pending_attrs = set()
                self.in_h3 = False
                self.link = None  # [href, title] while inside <A>
                self.links = []

            def handle_starttag(self, tag, attrs):
                if tag == "h3":
                    self.in_h3 = True
                    self.pending_folder = ""
                    self.pending_attrs = {name for name, _ in attrs}
                elif tag == "dl":
                    name, flags = self.pending_folder, self.pending_attrs
                    if name is None:  # the menu: a <DL> under the <H1>, not an <H3>
                        self.path.append(None)
                    elif HTML_TOOLBAR_ATTR in flags:
                        self.path.append(TOOLBAR)
                    else:
                        self.path.append(name.strip())
                    self.pending_folder = None
                    self.pending_attrs = set()
                elif tag == "a":
                    self.link = [dict(attrs).get("href", ""), ""]

            def handle_endtag(self, tag):
                if tag == "h3":
                    self.in_h3 = False
                elif tag == "dl" and self.path:
                    self.path.pop()
                elif tag == "a" and self.link:
                    self.links.append((list(self.path), self.link[0], self.link[1].strip()))
                    self.link = None

            def handle_data(self, data):
                if self.in_h3:
                    self.pending_folder += data
                elif self.link:
                    self.link[1] += data


        def links_from_html(text):
            parser = NetscapeBookmarks()
            parser.feed(text)
            return parser.links


        def links_from_json(text):
            links = []

            def walk(node, path):
                if node.get("type") == "text/x-moz-place":
                    links.append((path, node.get("uri", ""), node.get("title") or ""))
                    return
                if node.get("root") == JSON_TOOLBAR_ROOT:
                    path = path + [TOOLBAR]
                elif "root" not in node and node.get("title"):
                    path = path + [node["title"].strip()]
                for child in node.get("children", []):
                    walk(child, path)

            walk(json.loads(text), [])
            return links


        def toolbar_folders(path):
            """The folders below the Bookmarks Toolbar, or [] for a link not in one."""
            if TOOLBAR not in path:
                return []
            return [name for name in path[path.index(TOOLBAR) + 1:] if name]


        def label_key(name):
            """Labels that differ only in case, spaces or underscores are the same."""
            return re.sub(r"[\s_]+", " ", name.strip().lower())


        class Readeck:
            def __init__(self, base_url, token):
                self.base = base_url.rstrip("/") + "/api"
                self.token = token

            def request(self, method, path, body=None):
                req = urllib.request.Request(
                    self.base + path,
                    method=method,
                    data=json.dumps(body).encode() if body is not None else None,
                    headers={
                        "Authorization": f"Bearer {self.token}",
                        "Accept": "application/json",
                        "Content-Type": "application/json",
                    },
                )
                with urllib.request.urlopen(req, timeout=30) as resp:
                    data = resp.read()
                    return json.loads(data) if data else None

            def existing(self):
                """Normalised urls and label names of every bookmark."""
                urls, labels, offset, limit = set(), set(), 0, 100
                while True:
                    page = self.request("GET", f"/bookmarks?limit={limit}&offset={offset}")
                    if not page:
                        return urls, labels
                    for b in page:
                        urls.add(normalise(b.get("url", "")))
                        labels.update(b.get("labels") or [])
                    offset += len(page)

            def add(self, url, title, labels):
                body = {"url": url, "labels": labels}
                if title:
                    body["title"] = title
                self.request("POST", "/bookmarks", body)


        def read_token_file():
            try:
                with open(TOKEN_FILE) as f:
                    return f.read().strip()
            except OSError:
                return None


        def normalise(url):
            """Key for comparing links with what Readeck stored.

            Readeck saves the address it ends up at: fragment dropped, http upgraded to
            https, www. added or removed by redirects, query percent-encoding decoded.
            """
            s = urlsplit(url.strip())
            host = s.netloc.lower().removeprefix("www.")
            query = unquote(s.query)
            return host + unquote(s.path).rstrip("/") + (f"?{query}" if query else "")


        def main():
            ap = argparse.ArgumentParser(
                description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
            )
            ap.add_argument("export", help="Firefox bookmarks export, .html or .json")
            ap.add_argument(
                "--folder",
                action="append",
                dest="folders",
                help="only upload links in a folder of this name, at any depth (case ignored), repeatable; default: every folder",
            )
            ap.add_argument(
                "--url",
                default=os.environ.get("READECK_URL", DEFAULT_URL),
                help="Readeck address, or $READECK_URL (default: %(default)s)",
            )
            ap.add_argument(
                "--dry-run",
                action="store_true",
                help="list what would be uploaded; without a token, skips the duplicate check",
            )
            args = ap.parse_args()
            token = os.environ.get("READECK_TOKEN") or read_token_file()
            if not token and not args.dry_run:
                sys.exit(f"no API token: set READECK_TOKEN, or add the agenix secret {TOKEN_FILE}")

            with open(args.export, encoding="utf-8") as f:
                text = f.read()
            is_json = args.export.lower().endswith(".json") or text.lstrip().startswith("{")
            links = links_from_json(text) if is_json else links_from_html(text)

            only = {label_key(f) for f in args.folders or []}
            excluded = {label_key(f) for f in EXCLUDED_FOLDERS}
            wanted = {}  # normalised url -> (url, title, labels)
            for path, url, title in links:
                names = toolbar_folders(path)
                if not names or not url.startswith(("http://", "https://")):
                    continue
                lb = "/".join(names)
                folders = {label_key(name) for name in names}
                if folders & excluded:
                    continue
                key = normalise(url)
                if key in wanted:  # the same link in several folders: one bookmark, every label
                    if lb not in wanted[key][2]:
                        wanted[key][2].append(lb)
                    wanted[key][3].update(folders)
                else:
                    wanted[key] = (url, title, [lb], folders)
            # a link in several folders keeps every label when only some are selected
            wanted = {
                k: (url, title, labels)
                for k, (url, title, labels, folders) in wanted.items()
                if not only or only & folders
            }
            if not wanted:
                where = ", ".join(args.folders) if args.folders else "any folder"
                sys.exit(f"no http(s) links found in {where} on the Bookmarks Toolbar")

            readeck = Readeck(args.url, token)
            existing, labels_in_use = set(), set()
            if token:
                try:
                    existing, labels_in_use = readeck.existing()
                except urllib.error.URLError as e:
                    sys.exit(f"could not list bookmarks at {args.url}: {e}")
            # reuse Readeck's spelling of a label it already has
            spelling = {label_key(lb): lb for lb in sorted(labels_in_use)}
            for _, _, labels in wanted.values():
                labels[:] = list(dict.fromkeys(spelling.get(label_key(lb), lb) for lb in labels))

            new = [v for k, v in wanted.items() if k not in existing]
            counts = {}
            for _, _, labels in wanted.values():
                for lb in labels:
                    counts[lb] = counts.get(lb, 0) + 1
            print(
                f"{len(wanted)} links in folders "
                f"({', '.join(f'{lb} {n}' for lb, n in sorted(counts.items()))}), "
                f"{len(wanted) - len(new)} already in Readeck, {len(new)} to add"
            )

            failed = 0
            for url, title, labels in new:
                tags = ",".join(labels)
                if args.dry_run:
                    print(f"  would add {url} [{tags}]")
                    continue
                try:
                    readeck.add(url, title, labels)
                    print(f"  added {url} [{tags}]")
                except urllib.error.URLError as e:
                    failed += 1
                    print(f"  FAILED {url}: {e}", file=sys.stderr)
            if failed:
                sys.exit(f"{failed} failed")


        if __name__ == "__main__":
            main()
      '';
in
{
  scripts = [
    moonlight-qt-pipewire
    toggleRotateScreen
    readeck-import-bookmarks
  ];
}
