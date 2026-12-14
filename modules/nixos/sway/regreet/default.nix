# Graphical login: greetd starts a minimal Sway session as the `greeter` user,
# which runs ReGreet. Unlike a text-console greeter, Sway applies per-monitor
# scaling, so the 4K gets the same 1.5x scale as the desktop session.
#
# Monitor fallback: the greeter opens on workspace 1, which prefers DP-1 (4K)
# and falls back to HDMI-A-1 when DP-1 isn't connected. If the 4K is unplugged
# while the greeter is up, Sway moves the workspace to the remaining monitor.
{ config, lib, pkgs, ... }:

let
  sway = config.programs.sway.package;
  swayCmd = "${sway}/bin/sway" + lib.optionalString (builtins.elem "nvidia" config.services.xserver.videoDrivers) " --unsupported-gpu";

  greeterSwayConfig = pkgs.writeText "greeter-sway-config" ''
    # Match the desktop session's 4K scaling (modules/home-manager/sway)
    output DP-1 scale 1.5
    output * bg #101014 solid_color

    # Prefer the 4K; use the 1080p when it's absent
    workspace 1 output DP-1 HDMI-A-1

    default_border none
    seat * hide_cursor 5000

    # Power displays off after 15s without input; any input wakes them
    exec ${pkgs.swayidle}/bin/swayidle -w \
      timeout 15 '${sway}/bin/swaymsg "output * power off"' \
      resume '${sway}/bin/swaymsg "output * power on"'

    # Focus workspace 1 first so ReGreet opens there, then end the greeter
    # session once ReGreet exits (after a successful login)
    exec "${sway}/bin/swaymsg workspace 1; ${lib.getExe config.services.displayManager.regreet.package}; ${sway}/bin/swaymsg exit"
  '';
in
{
  services.displayManager.regreet = {
    enable = true;
    settings = {
      GTK.application_prefer_dark_theme = true;
      appearance.greeting_msg = "Welcome back";
      widget.clock = {
        format = "%a %d %b  %H:%M";
        resolution = "1s";
      };
    };
  };

  # Run ReGreet inside Sway rather than the module's default (cage), so the
  # outputs get Sway's per-monitor scaling and the fallback described above
  services.greetd.settings.default_session = {
    command = lib.mkForce "${pkgs.dbus}/bin/dbus-run-session ${swayCmd} --config ${greeterSwayConfig}";
    user = "greeter";
  };

  # Text consoles (Ctrl+Alt+F2 etc.) use kmscon instead of the kernel console:
  # nicer fonts, and a way in if the graphical greeter ever fails
  fonts.packages = [ pkgs.fira-code ];
  services.kmscon = {
    enable = true;
    config = {
      hwaccel = true;
      font-name = "Fira Code";
    };
  };
}
