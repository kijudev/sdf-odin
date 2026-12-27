{
  description = "SDF renderer - Odin + SDL3 GPU + Slang";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Must match imgui_version in libs/imgui/build.py.
    imgui = {
      url = "github:ocornut/imgui/v1.93.0-docking";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      imgui,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      runtimeLibs =
        pkgs: with pkgs; [
          sdl3
          vulkan-loader
          libGL
          wayland
          libxkbcommon
          libx11
          libxcursor
          libxrandr
          libxi
        ];
    in
    {
      packages = forAllSystems (pkgs: {
        default = pkgs.clangStdenv.mkDerivation {
          pname = "sdf-odin";
          version = self.shortRev or self.dirtyShortRev or "dev";
          src = ./.;

          nativeBuildInputs = with pkgs; [
            odin
            shader-slang
            just
            python3
            git
            makeWrapper
          ];
          buildInputs = [ pkgs.sdl3 ];

          env.NIX_ENFORCE_PURITY = 0;

          postPatch = ''
            cp -r ${imgui} libs/imgui/imgui
            mkdir -p libs/imgui/backend_deps/SDL3
            ln -s ${pkgs.sdl3.dev}/include libs/imgui/backend_deps/SDL3/include
            chmod -R u+w libs/imgui
          '';

          buildPhase = ''
            runHook preBuild
            export HOME=$TMPDIR
            just imgui
            just release
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            install -Dm755 build/sdf $out/bin/sdf
            wrapProgram $out/bin/sdf --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath (runtimeLibs pkgs)}
            runHook postInstall
          '';

          meta.mainProgram = "sdf";
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            odin
            ols
            just
            clang
            python3
            shader-slang
            sdl3
            vulkan-tools
            vulkan-validation-layers
          ];

          LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath (runtimeLibs pkgs);
          LIBRARY_PATH = pkgs.lib.makeLibraryPath [ pkgs.sdl3 ];
          VK_LAYER_PATH = "${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d";
        };
      });
    };
}
