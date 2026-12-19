# NordVPN client (nordvpnd daemon + `nordvpn` CLI + `nordvpn-gui`).
# The nixpkgs module also enables systemd-resolved (nordvpnd sets DNS through it)
# and trusts the `nordlynx` interface in the firewall.
#
# One-time setup after rebuilding (log out and back in first so the group applies):
#   nordvpn login
#   nordvpn set allowlist add subnet 100.64.0.0/10   # keep Tailscale reachable
#
# Day to day: `nordvpn c [country]`, `nordvpn d`, `nordvpn status`.
# Settings (`nordvpn set …`) are stored imperatively in /var/lib/nordvpn,
# not here, and must be redone on a fresh install.
#
# Caution: Tailscale and NordVPN both rewrite routing and firewall rules.
# SSH here is tailnet-only, so test that the tailnet survives `nordvpn c`
# (and especially `nordvpn set killswitch on`) while at the machine.
{
  services.nordvpn.enable = true;

  # Lets blake talk to the nordvpnd socket without sudo
  users.users.blake.extraGroups = [ "nordvpn" ];
}
