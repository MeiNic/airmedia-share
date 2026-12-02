# AirMedia Share as a Nix package. Python versions come from nixpkgs, so they can differ
# slightly from the pins in requirements.txt.
{ lib
, stdenv
, python3
, makeWrapper
, wrapGAppsHook3
, gobject-introspection
, gtk3
, libnotify
, libwnck
, gst_all_1
, pipewire
, pulseaudio   # parec and pactl
, xdg-utils    # xdg-open, used by "Run self-check"
}:

let
  pythonEnv = python3.withPackages (ps: with ps; [
    aiortc
    av
    numpy
    websockets
    pygobject3
  ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "airmedia-share";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      (lib.fileset.fileFilter (file: file.hasExt "py") ./airmedia_share)
      (lib.fileset.fileFilter (file: file.hasExt "py") ./tests)
      ./data/airmedia-share.desktop.in
    ];
  };

  nativeBuildInputs = [
    makeWrapper
    wrapGAppsHook3
    gobject-introspection
  ];

  # wrapGAppsHook3 sets the GI typelib and GStreamer plugin (pipewiresrc) paths from these.
  buildInputs = [
    pythonEnv
    gtk3
    libnotify
    libwnck
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    pipewire
  ];

  dontBuild = true;

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    export HOME="$TMPDIR"
    # Left out because the build sandbox cannot run them: LoopbackTest needs a
    # non-loopback network interface for WebRTC, AncestorsTest a real parent process.
    AIRMEDIA_SKIP_GUI_TESTS=1 ${pythonEnv}/bin/python - <<'PY'
    import sys
    import unittest

    HOST_ONLY = {"LoopbackTest", "AncestorsTest"}

    def leaves(suite):
        for test in suite:
            if isinstance(test, unittest.TestSuite):
                yield from leaves(test)
            else:
                yield test

    loader = unittest.TestLoader()
    selected = unittest.TestSuite(
        t for t in leaves(loader.discover("tests", top_level_dir="."))
        if type(t).__name__ not in HOST_ONLY)
    result = unittest.TextTestRunner(verbosity=1).run(selected)
    sys.exit(0 if result.wasSuccessful() else 1)
    PY
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/airmedia-share $out/share/applications
    cp -r airmedia_share $out/share/airmedia-share/

    substitute data/airmedia-share.desktop.in $out/share/applications/airmedia-share.desktop \
      --replace-fail "@BIN@" "$out/bin/airmedia-share"

    makeWrapper ${pythonEnv}/bin/python3 $out/bin/airmedia-share \
      --add-flags "-m" --add-flags "airmedia_share" \
      --prefix PYTHONPATH : $out/share/airmedia-share \
      --set PYTHONNOUSERSITE 1 \
      --prefix PATH : ${lib.makeBinPath [ pulseaudio xdg-utils ]}

    runHook postInstall
  '';

  meta = {
    description = "Present a Linux desktop, or one window, with sound on a Crestron AirMedia TV";
    longDescription = ''
      A small desktop app that speaks the Crestron AirMedia protocol (WebSocket on TCP 7300,
      then WebRTC), so a Linux computer can share its screen or one window to an AirMedia
      receiver without a browser. Works on X11 and on Wayland through the desktop's
      screen-sharing portal.
    '';
    homepage = "https://github.com/Just-Antonio/airmedia-share";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "airmedia-share";
  };
})
