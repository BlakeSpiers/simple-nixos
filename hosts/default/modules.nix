{ config, lib, pkgs, ...}: {
  imports = [
    ../../modules/nixos/connectivity
    ../../modules/nixos/gnome
    ../../modules/nixos/herdr
    ../../modules/nixos/nvidia
    ../../modules/nixos/sway
  ];
}
