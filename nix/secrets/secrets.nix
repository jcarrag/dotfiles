# Create secret file
# > agenix -e secret1.age
# Update all secret files with new publicKeys
# > agenix -r

with (import ../sshPublicKeys.nix);
let
  trusted-systems = [
    # user keys (needed to edit secrets; see age.identityPaths in modules/secrets.nix)
    hm90_james
    fwk_james
    lunar-fwk_james
    # host keys (decryption at activation)
    hm90_host
    fwk_host
    lunar-fwk_host
  ];
in
{
  "dawarich_db_pass.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "pushover_user.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "pushover_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "immich_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "readeck_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "putioarr_pass.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "putio_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "podsync_youtube_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "podsync_playlist_id.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sonarr_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "radarr_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_api_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_frugal_user.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_frugal_pass.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_eweka_user.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_eweka_pass.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_blocknews_user.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "sabnzbd_blocknews_pass.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "kavita_token_key.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "dawarich_env.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "readeck_env.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "slskd_env.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  "frigate_number_plates.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  # Contains:
  # Host deluge
  #     HostName $DELUGE_HOST
  #     User $DELUGE_USER
  #     IdentityFile /root/.ssh/ultra_vps
  "deluge_ssh_config.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  # Contains:
  # Host linode
  #     HostName $LINODE_HOST
  #     User $LINODE_USER
  #     IdentityFile /home/james/.ssh/id_ed25519
  "linode_ssh_config.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  # Full rclone.conf containing a [gdrive] remote (type = drive) with its OAuth
  # token. Generate with `rclone config` on a machine with a browser, then
  # paste the resulting ~/.config/rclone/rclone.conf here.
  "rclone_conf.age" = {
    publicKeys = trusted-systems;
    armor = true;
  };
  # FxA session token from `mozwire --print-token`, used non-interactively
  # by `mozwire relay save` to refresh WireGuard relay configs at boot.
  "mozwire_token.age" = {
    # nuc only runs wireproxy, so it is a recipient of this secret alone
    # rather than a member of trusted-systems.
    publicKeys = trusted-systems ++ [ nuc_host ];
    armor = true;
  };
}
