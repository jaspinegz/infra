let
  flake = import ../default.nix;
  keys  = flake.outputs.flakeModules.berry-keys;
  withDefault = k: (k ++ keys.ssh.groups.privileged.keys);
in
with keys.ssh.groups;
with keys.ssh.hosts;

{
  # GitHub
  "agenix/nix/github-access-token.age".publicKeys = keys.ssh.groups.privileged.keys;
  # Nix
  "agenix/nix/berry-privileged.age".publicKeys = keys.ssh.groups.privileged.keys;
  ### Wireguard
  "agenix/wireguard/001-key.age".publicKeys = (withDefault hyperberry.keys);
  ### Tailscale
  # hosts
  "agenix/tailscale/hosts/hyperberry.age".publicKeys   = (withDefault hyperberry.keys);
  "agenix/tailscale/hosts/blueberry.age".publicKeys    = (withDefault blueberry.keys);
  "agenix/tailscale/hosts/publicproxy.age".publicKeys  = (withDefault publicproxy.keys);
  "agenix/tailscale/hosts/piberry.age".publicKeys      = (withDefault piberry.keys);
  "agenix/tailscale/hosts/tauberry.age".publicKeys     = (withDefault tauberry.keys);
  "agenix/tailscale/hosts/foo2berry.age".publicKeys    = (withDefault foo2berry.keys);
  # guests
  "agenix/tailscale/guests/vm-gos-update-server.age".publicKeys = (withDefault vm-gos-update-server.keys);
  "agenix/tailscale/guests/vm-immich.age".publicKeys       = (withDefault vm-immich.keys);
  "agenix/tailscale/guests/vm-jellyfin.age".publicKeys     = (withDefault vm-jellyfin.keys);
  "agenix/tailscale/guests/vm-nvidia.age".publicKeys       = (withDefault vm-nvidia.keys);
  "agenix/tailscale/guests/vm-agent.age".publicKeys        = (withDefault vm-agent.keys);
  "agenix/tailscale/guests/vm-trilium.age".publicKeys      = (withDefault vm-trilium.keys);
  "agenix/tailscale/guests/vm-vikunja.age".publicKeys      = (withDefault vm-vikunja.keys);
  "agenix/tailscale/guests/vx-jupiter.age".publicKeys      = (withDefault vx-jupiter.keys);
  "agenix/tailscale/guests/foo2berry-vm-proxy.age".publicKeys  = (withDefault foo2berry-vm-proxy.keys);
  "agenix/tailscale/guests/foo2berry-vm-immich.age".publicKeys = (withDefault foo2berry-vm-immich.keys);
  "agenix/tailscale/guests/vm-mc-bmo.age".publicKeys = (withDefault vm-mc-bmo.keys);
  # hyperberry
  "agenix/hyperberry/restic-password.age".publicKeys = (withDefault hyperberry.keys);
  "agenix/hyperberry/restic-envvars.age".publicKeys  = (withDefault hyperberry.keys);
  "agenix/hyperberry/jenkins-gpg-key.age".publicKeys = (withDefault hyperberry.keys);
  "agenix/hyperberry/jjb-token.age".publicKeys       = (withDefault hyperberry.keys);
  "agenix/hyperberry/cloudflare-key.age".publicKeys  = (withDefault hyperberry.keys);
  # piberry
  "agenix/piberry/cloudflare-key.age".publicKeys     = (withDefault wg.keys);
  # tauberry
  "agenix/tauberry/mopidy-conf.age".publicKeys       = (withDefault tauberry.keys);
  # weirdfi.sh
  "agenix/weirdfi.sh/cloudflare-key.age".publicKeys  = (withDefault weirdfish-cax11-4gb.keys);
  "agenix/weirdfi.sh/restic-password.age".publicKeys = (withDefault weirdfish-cax11-4gb.keys);
  "agenix/weirdfi.sh/restic-envvars.age".publicKeys  = (withDefault weirdfish-cax11-4gb.keys);
  # wg
  "agenix/wg/Wi-Fi.age".publicKeys = (withDefault wg.keys);
  # foo2berry
  "agenix/foo2berry/foo2berry-data-key.age".publicKeys = (withDefault foo2berry.keys);
  "agenix/foo2berry/cloudflare-key.age".publicKeys     = (withDefault foo2berry-vm-immich.keys ++ foo2berry-vm-proxy.keys);
  "agenix/foo2berry/restic-password.age".publicKeys    = (withDefault foo2berry.keys);
  "agenix/foo2berry/restic-envvars.age".publicKeys     = (withDefault foo2berry.keys);
  # socials
  "agenix/socials/discord-user-token.age".publicKeys = hyperberry.keys;
}
