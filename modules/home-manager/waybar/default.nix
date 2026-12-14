# Waybar replaces swaybar (disabled in modules/home-manager/sway via `bars = [ ]`).
# Main reason: its tray renders applet menus (DBusMenu), which swaybar can't,
# so clicking nm-applet / blueman-applet actually opens their menus.
{ pkgs, ... }:

{
  # Glyphs used in the module formats below
  home.packages = [ pkgs.font-awesome ];
  fonts.fontconfig.enable = true;

  programs.waybar = {
    enable = true;

    # Started by systemd with the sway session; also provides tray.target,
    # which the tray applets wait for.
    systemd.enable = true;

    settings.mainBar = {
      layer = "top";
      position = "bottom";
      height = 26;
      spacing = 4;

      modules-left = [ "sway/workspaces" "sway/mode" ];
      modules-center = [ "sway/window" ];
      modules-right = [ "pulseaudio" "cpu" "memory" "disk" "clock" "tray" ];

      "sway/window".max-length = 80;

      pulseaudio = {
        format = "{icon} {volume}%";
        format-muted = " muted";
        format-icons.default = [ "" "" "" ];
        on-click = "${pkgs.pamixer}/bin/pamixer -t";
        scroll-step = 5;
      };

      cpu = {
        format = " {load:.2f}";
        tooltip-format = "CPU {usage}%";
      };

      memory = {
        format = " {used:.1f} / {total:.1f} GiB";
      };

      disk = {
        path = "/";
        format = " {free} free";
      };

      clock = {
        format = "{:%a %d %b  %H:%M}";
        tooltip-format = "<tt>{calendar}</tt>";
      };

      tray = {
        icon-size = 18;
        spacing = 8;
      };
    };

    style = ''
      * {
        font-family: monospace, "Font Awesome 6 Free";
        font-size: 13px;
        min-height: 0;
      }

      window#waybar {
        background: #000000;
        color: #ffffff;
      }

      #workspaces button {
        padding: 0 8px;
        color: #888888;
        border-radius: 0;
      }

      #workspaces button.focused {
        background: #285577;
        color: #ffffff;
      }

      #workspaces button.urgent {
        background: #900000;
        color: #ffffff;
      }

      #mode {
        background: #900000;
        padding: 0 8px;
      }

      #pulseaudio, #cpu, #memory, #disk, #clock, #tray {
        padding: 0 8px;
      }

      #pulseaudio.muted {
        color: #888888;
      }

      #tray > .needs-attention {
        background: #900000;
      }
    '';
  };
}
