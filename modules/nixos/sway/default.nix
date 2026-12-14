{ pkgs, ... }:

{
  imports = [
    # ./gtkgreet
    ./regreet
    # ./tuigreet
  ];

  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
  };

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  programs.xwayland.enable = true;

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Let gdk-pixbuf load SVGs. swaybar renders tray icons with it, and many applets
  # (e.g. blueman) ship SVG icons; without this they show as a broken-image face.
  programs.gdk-pixbuf.modulePackages = [ pkgs.librsvg ];

  xdg.portal = {
    enable = true;
    wlr.enable = true;
  };
}