{ config, lib, pkgs, ... }:

let
  swayCmd = "sway" + lib.optionalString (builtins.elem "nvidia" config.services.xserver.videoDrivers) " --unsupported-gpu";
in
{
  fonts.packages = [ pkgs.fira-code ];

  # tuigreet runs on the kernel console, where swayidle can't reach it. Use the
  # kernel's own console blanking instead: after 15s without keyboard input the
  # console blanks, and through nvidia-drm's fbdev that powers the displays off.
  # A keypress wakes them. Sway's VT is in graphics mode, so this doesn't touch it.
  boot.kernelParams = [ "consoleblank=15" ];

  services.kmscon = {
    enable = true;
    config = {
      hwaccel = true;
      font-name = "Fira Code";
    };
  };

  # Consider gtkgreet instead of tuigreet for GUI
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd \"${swayCmd}\" --remember --asterisks --user-menu";
        user = "greeter";
      };
    };
  };
}
