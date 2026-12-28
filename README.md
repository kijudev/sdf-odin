# sdf-odin

A real-time signed distance field renderer written in [Odin](https://odin-lang.org), using the SDL3 GPU API and [Slang](https://shader-slang.org) shaders.

![Blended SDF shapes lit by colored point lights](./assets/screenshots/life-on-mars.png)
![Green Valley](./assets/screenshots/green-valley.png)

Every shape is a distance function, ray marched per pixel in one fullscreen pass. Shapes that come close melt into each other, colors included.

## Features

- **Edits:** the scene is an ordered list of primitives, each added, subtracted or intersected with a smoothness of its own.
- **Primitives:** sphere, box, torus, capsule, cylinder and terrain patch.
- **Displacement:** 2D height noise for terrain on a box, 3D noise for bumps on any primitive.
- **Lighting:** a sun and colored point lights with soft shadows, sky ambient and fog.
- **UI:** a docked Dear ImGui editor: outliner and inspector by default, history, scene settings and shortcuts from the menu bar.

## Install

Needs a GPU with Vulkan drivers.

**Linux:** download `sdf-odin-linux-x86_64.tar.gz` from [Releases](https://github.com/kijudev/sdf-odin/releases), extract it and run `./sdf`. SDL3 is bundled; glibc 2.39+ is required (Ubuntu 24.04+, Fedora 40+, Arch).

### Nix

Builds from source, about a minute the first time:

```sh
nix run github:kijudev/sdf-odin          # run without installing
nix profile add github:kijudev/sdf-odin  # install
nix run github:kijudev/sdf-odin/v0.1.0   # a tagged version
```

Or as a flake input:

```nix
inputs.sdf-odin = {
  url = "github:kijudev/sdf-odin";
  inputs.nixpkgs.follows = "nixpkgs";
};

environment.systemPackages = [ inputs.sdf-odin.packages.${pkgs.system}.default ];
```

Outside NixOS the Vulkan driver may need [nixGL](https://github.com/nix-community/nixGL).

## Running

The dev shell provides Odin, Slang, SDL3, clang and `just`:

```sh
nix develop
just imgui  # once, builds the Dear ImGui static library
just run
```

## Libraries

- [`libs/ecs`](libs/ecs/README.md) - an ECS library of my own making - https://github.com/kijudev/ecs-odin.
- [`libs/shape`](libs/shape) - a serialization library of my own making - https://github.com/kijudev/shape-odin.
- [`libs/imgui`](libs/imgui) - [odin-imgui](https://gitlab.com/L-4/odin-imgui) bindings for [Dear ImGui](https://github.com/ocornut/imgui), generated with [dear_bindings](https://github.com/dearimgui/dear_bindings).
- [SDL3](https://github.com/libsdl-org/SDL) - windowing, input and the [GPU API](https://wiki.libsdl.org/SDL3/CategoryGPU), through Odin's `vendor:sdl3`.
- [Slang](https://shader-slang.org) - shader language, compiled to SPIR-V at runtime.
- [DM Mono](https://github.com/googlefonts/dm-mono) - the UI font, under the [SIL Open Font License](assets/fonts/OFL.txt).

## Sources

- Mike Turitzin - [I'm making a game engine based on dynamic signed distance fields (SDFs)](https://www.youtube.com/watch?v=il-TXbn5iMA).
- Sebastian Lague - [Coding Adventure: Ray Marching](https://www.youtube.com/watch?v=Cp5WWtMoeKg).
- John C. Hart - [Sphere Tracing](https://graphics.stanford.edu/courses/cs348b-20-spring-content/uploads/hart.pdf) (1996). The paper behind ray marching distance fields.
- Ken Perlin - [An Image Synthesizer](https://doi.org/10.1145/325165.325247) (SIGGRAPH 1985). Where procedural noise started.
- Inigo Quilez - [Rendering Worlds with Two Triangles](https://iquilezles.org/articles/nvscene2008/rwwtt.pdf) (NVScene 2008). The fullscreen-pass approach used here.
- Inigo Quilez - articles on [distance functions](https://iquilezles.org/articles/distfunctions/), [smooth minimum](https://iquilezles.org/articles/smin/), [soft shadows](https://iquilezles.org/articles/rmshadows/), [normals](https://iquilezles.org/articles/normalsSDF/), [fBm](https://iquilezles.org/articles/fbm/), [terrain marching](https://iquilezles.org/articles/terrainmarching/) and [fog](https://iquilezles.org/articles/fog/).
- Jamie Wong - [Ray Marching and Signed Distance Functions](https://jamie-wong.com/2016/07/15/ray-marching-signed-distance-functions/). A gentle introduction.
- Mercury - [hg_sdf](https://mercury.sexy/hg_sdf/), a demoscene SDF library.
- Patricio Gonzalez Vivo and Jen Lowe - [The Book of Shaders: Fractal Brownian Motion](https://thebookofshaders.com/13/).
