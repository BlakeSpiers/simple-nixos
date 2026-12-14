{ config, pkgs, osConfig, ... }:
  let
    # swaymsg -t get_outputs

    # DP-1: 4K monitor (3840x2160) at 1.5x scale
    dp1 = {
      width = 3840;
      height = 2160;
      scale = 1.5;
    };

    # HDMI-A-1: 1080p monitor (1920x1080) at 1.0x scale
    mon1080p = {
      width = 1920;
      height = 1080;
      scale = 1.0;
    };

    # Round to nearest integer
    round = n: builtins.floor (n+ 0.5);

    # Helper: calculates logical dimensions
    logical = monitor: {
      width = monitor.width / monitor.scale;
      height = monitor.height / monitor.scale;
    };

    # Function to center-align vertically
    centerAlign = primary: secondary: 
      let
        lp = logical primary;
        ls = logical secondary;
      in {
      x = round lp.width;
      y = round ((lp.height - ls.height) / 2);
    };

    # Use the function
    posDP1 = "0 0"; # Primary at top-left
    posMonResult = centerAlign dp1 mon1080p;
    posMon = "${builtins.toString posMonResult.x} ${builtins.toString posMonResult.y}";

    # Drag a region: saves it to ~/Pictures and copies the image to the clipboard
    # (paste into Claude Code with Ctrl+V). Esc cancels without saving anything.
    screenshotRegion = pkgs.writeShellScript "screenshot-region" ''
      set -eu
      geometry=$(${pkgs.slurp}/bin/slurp) || exit 0
      mkdir -p "$HOME/Pictures"
      file="$HOME/Pictures/screenshot-$(date +%Y%m%d-%H%M%S).png"
      ${pkgs.grim}/bin/grim -g "$geometry" "$file"
      ${pkgs.wl-clipboard}/bin/wl-copy --type image/png < "$file"
    '';
  in {

  home.packages = with pkgs; [
    swaylock
    swayidle
    wl-clipboard
    wdisplays
    wlogout
    wofi
    grim
    slurp

    # audio controls
    pamixer
    playerctl
    wob

    # file manager
    thunar
    gvfs

    # gtk
    adwaita-icon-theme
    gnome-themes-extra
  ];

  xdg.configFile."swaylock/config".text = ''
    color=000000
    show-failed-attempts
  '';

  # Lock after 10 minutes without input. While locked, power the displays off after
  # 15s without input; any input powers them back on.
  # Runs as a systemd user service tied to the sway session.
  services.swayidle = {
    enable = true;
    timeouts = [
      {
        # Manual lock: the idle clock restarts with the keypress that locked
        timeout = 15;
        command = "if ${pkgs.procps}/bin/pgrep -x swaylock; then ${pkgs.sway}/bin/swaymsg 'output * power off'; fi";
        resumeCommand = "${pkgs.sway}/bin/swaymsg 'output * power on'";
      }
      {
        timeout = 600;
        command = "${pkgs.swaylock}/bin/swaylock -f";
      }
      {
        # Auto lock: no input arrives after it, so the 15s timer above has already
        # fired and won't fire again. Power off 15s after the auto lock instead.
        timeout = 615;
        command = "${pkgs.sway}/bin/swaymsg 'output * power off'";
        resumeCommand = "${pkgs.sway}/bin/swaymsg 'output * power on'";
      }
    ];
    # Lock before suspending so the machine wakes up locked
    # (-w in extraArgs makes swayidle wait for the lock before sleep proceeds)
    events.before-sleep = "${pkgs.swaylock}/bin/swaylock -f";
  };

  # Bluetooth tray applet (needs services.blueman at system level, see
  # modules/nixos/connectivity). Sway doesn't run XDG autostart, so start it here.
  services.blueman-applet.enable = true;
  systemd.user.services.blueman-applet.Unit.After = [ "waybar.service" ];

  wayland.windowManager.sway = {
    enable = true;
    config = rec {
      modifier = "Mod4";
      # terminal = "kitty";

      # Discover references with `swaymsg -t get_tree | grep -i appName` and use `app_id` or `class`
      assigns = {
        "1" = [{ app_id = "^code$"; } { app_id = "^herdr"; }];
        "4" = [{ app_id = "^firefox$"; }];
      };

      # No swaybar: Waybar (modules/home-manager/waybar) is the bar, started by systemd.
      bars = [ ];

      startup = [
        {command = "code";}
        {command = "firefox";}
        {command = "herdr-app";}
        {command = "rm -f ~/.wobpipe && mkfifo ~/.wobpipe && tail -f ~/.wobpipe | wob &";}
      ];

      output = {
        # Primary display
        DP-1 = {
          scale = builtins.toString dp1.scale;
          pos = posDP1;
        };

        # 1080p secondary monitor
        HDMI-A-1 = {
          scale = builtins.toString mon1080p.scale;
          pos = posMon;
          # pos = "2560 0"; # 3840/1.5
        };
      };

      workspaceOutputAssign = [
        { workspace = "1"; output = "DP-1"; }
        { workspace = "2"; output = "DP-1"; }
        { workspace = "3"; output = "DP-1"; }
        { workspace = "4"; output = "HDMI-A-1"; }
        { workspace = "5"; output = "HDMI-A-1"; }
        { workspace = "6"; output = "HDMI-A-1"; }
        { workspace = "7"; output = "HDMI-A-1"; }
        { workspace = "8"; output = "HDMI-A-1"; }
        { workspace = "9"; output = "HDMI-A-1"; }
        { workspace = "10"; output = "HDMI-A-1"; }
      ];
    };

    # Using extraConfig instead of keybinds to prevent overriding defaults
    extraConfig = ''
      # Decrease volume
      bindsym XF86AudioLowerVolume exec pamixer -d 5 && pamixer --get-volume | tee ~/.wobpipe > /dev/null
      # Increase volume
      bindsym XF86AudioRaiseVolume exec pamixer -i 5 && pamixer --get-volume | tee ~/.wobpipe > /dev/null
      # Mute toggle (show 0 or 100 accordingly)
      bindsym XF86AudioMute exec pamixer -t && (pamixer --get-mute | grep true && echo 0 || pamixer --get-volume) | tee ~/.wobpipe > /dev/null
      # Media control (optional)
      bindsym XF86AudioPlay  exec playerctl play-pause
      bindsym XF86AudioNext  exec playerctl next
      bindsym XF86AudioPrev  exec playerctl previous
      # Screenshots
      bindsym Print exec grim ~/Pictures/screenshot-$(date +%Y%m%d-%H%M%S).png
      bindsym Shift+Print exec ${screenshotRegion}
      # Logitech fn+F8 screenshot key sends Super+Shift+S
      bindsym Mod4+Shift+s exec ${screenshotRegion}
      # File manager
      bindsym Mod4+Shift+f exec thunar
    '';
  };  

  gtk = {
    enable = true;
    theme.name = "Adwaita-dark";
    gtk4.theme = null;
  };

  dconf.settings = {
    "org/gnome/desktop/interface".color-scheme = "prefer-dark";
  };
}
