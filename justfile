default: run

imgui:
    cd libs/imgui && python3 build.py

build:
    mkdir -p build
    odin build src -out:build/sdf -debug

run: build
    ./build/sdf
