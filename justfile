default: run

imgui:
    cd libs/imgui && python3 build.py

shaders:
    mkdir -p build/shaders
    slangc shaders/sdf.slang -target spirv -profile spirv_1_0 -warnings-disable 50011 -entry vertex_main -stage vertex -o build/shaders/vertex.spv
    slangc shaders/sdf.slang -target spirv -profile spirv_1_0 -warnings-disable 50011 -entry fragment_main -stage fragment -o build/shaders/fragment.spv

build: shaders
    odin build src -out:build/sdf -debug

run: build
    ./build/sdf

# $ORIGIN rpath lets a bundled libSDL3.so.0 next to the binary be found.
release: shaders
    odin build src -out:build/sdf -o:speed -extra-linker-flags:'-Wl,-rpath,$ORIGIN'
