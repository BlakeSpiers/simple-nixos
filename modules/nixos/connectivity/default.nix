# Wi-Fi and Bluetooth: daemons plus tray applets for Sway's bar.
# The Bluetooth tray applet itself is started from Home Manager
# (services.blueman-applet in modules/home-manager/sway).
{
  # Bluetooth stack (previously only enabled implicitly by the GNOME module)
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # blueman-manager GUI plus the D-Bus services the tray applet needs
  services.blueman.enable = true;

  # NetworkManager tray applet; runs as a user service on graphical-session.target
  # and registers via StatusNotifierItem so the bar (Waybar) can show it
  programs.nm-applet.enable = true;
  # Start after Waybar so the tray (StatusNotifierWatcher) already exists
  systemd.user.services.nm-applet.after = [ "waybar.service" ];
}
