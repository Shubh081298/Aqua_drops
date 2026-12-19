#!/usr/bin/env bash
# Builds and runs the PC logic tests (needs clang++ from LLVM MinGW, or any g++/clang++).
#   ./run_tests.sh            hub + node tests
#   ./run_tests.sh -v t07...  one hub test with the hub's Serial log
set -e
cd "$(dirname "$0")"
CXX="${CXX:-$(ls -d /c/Users/*/AppData/Local/Microsoft/WinGet/Packages/MartinStorsjo.LLVM-MinGW.UCRT*/*/bin/clang++.exe 2>/dev/null | head -1)}"
CXX="${CXX:-clang++}"
mkdir -p build
FLAGS="-std=c++17 -O1 -static -Wall -Wno-unused-function -Wno-unused-variable -Istub"
cmp ../hub/hub_firmware/lora_protocol.h ../node/node_firmware/lora_protocol.h && echo "protocol headers identical"
"$CXX" $FLAGS test_hub.cpp  -o build/test_hub.exe
"$CXX" $FLAGS test_node.cpp -o build/test_node.exe
./build/test_hub.exe "$@"
./build/test_node.exe
