{ pkgs, lib, ... }:

# T3 Code desktop app and `t3` CLI, packaged from upstream's AppImage rather
# than nixpkgs. nixpkgs builds it from source and has lagged upstream by weeks
# at a time (0.1.8 -> 0.1.17 skipped eight releases), while upstream ships
# about twice a week. Version and hash live in source.json; bump them with
# ./update-t3code.sh (./update.sh runs it too). Always update through Nix: the
# in-app updater is turned off because it can't replace a Nix store path.
let
  source = lib.importJSON ./source.json;
  pname = "t3code";
  inherit (source) version;

  src = pkgs.fetchurl {
    url = "https://github.com/pingdotgg/t3code/releases/download/v${version}/T3-Code-x86_64.AppImage";
    inherit (source) hash;
  };

  contents = pkgs.appimageTools.extractType2 { inherit pname version src; };

  # Agent CLIs and tools the app (and its server child) can find on PATH.
  runtimePackages = with pkgs; [
    claude-code
    codex
    gh
    git
  ];

  # The AppImage's binaries are built for a generic Linux and only run inside
  # an FHS sandbox. This one runs whatever command it is given, so the desktop
  # app and the CLI can share it.
  # (buildFHSEnv directly: appimageTools.wrapAppImage forces its own runScript.)
  fhs = pkgs.buildFHSEnv (
    pkgs.appimageTools.defaultFhsEnvArgs
    // {
      pname = "t3code-fhs";
      inherit version;
      targetPkgs =
        p:
        [ pkgs.appimageTools.appimage-exec p.libsecret ]
        ++ pkgs.appimageTools.defaultFhsEnvArgs.targetPkgs p;
      runScript = pkgs.writeShellScript "t3code-fhs-exec" ''exec "$@"'';
    }
  );

  t3code = pkgs.runCommand "${pname}-${version}"
    {
      nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
      meta = {
        description = "Desktop app for coding agents (upstream AppImage)";
        homepage = "https://github.com/pingdotgg/t3code";
        mainProgram = "t3code-desktop";
        platforms = [ "x86_64-linux" ];
        sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      };
    }
    ''
      common=(
        --prefix PATH : ${lib.makeBinPath runtimePackages}
        # Upstream has no setting to turn telemetry off, so opt out here.
        # https://github.com/pingdotgg/t3code/issues/1397
        --set-default T3CODE_TELEMETRY_ENABLED false
        # Use nixpkgs cloudflared for T3 Connect instead of a runtime download.
        --set-default T3CODE_CLOUDFLARED_PATH ${lib.getExe pkgs.cloudflared}
      )

      # The app writes its own t3code:// handler and relaunches itself through
      # this path; left unset, both would point at the raw binary, which can't
      # run outside the sandbox.
      makeWrapper ${fhs}/bin/t3code-fhs $out/bin/t3code-desktop "''${common[@]}" \
        --set-default T3CODE_DESKTOP_LAUNCHER_PATH $out/bin/t3code-desktop \
        --set-default T3CODE_DISABLE_AUTO_UPDATE true \
        --add-flags "appimage-exec.sh -w ${contents} --"

      # Same CLI the app's own ~/.t3/bin/t3 shim would run. Being on PATH also
      # stops the app from writing that shim, which wouldn't work on NixOS.
      makeWrapper ${fhs}/bin/t3code-fhs $out/bin/t3 "''${common[@]}" \
        --set ELECTRON_RUN_AS_NODE 1 \
        --add-flags "${contents}/t3code ${contents}/resources/app.asar/apps/server/dist/bin.mjs"

      install -Dm644 ${contents}/t3code.desktop $out/share/applications/t3code.desktop
      substituteInPlace $out/share/applications/t3code.desktop \
        --replace-fail 'Exec=AppRun %U' 'Exec=t3code-desktop %U'
      cp -r ${contents}/usr/share/icons $out/share/icons
    '';
in
{
  home.packages = [ t3code ];
}
