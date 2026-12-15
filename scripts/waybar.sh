#!/usr/bin/env bash

tag=0.16.0
git clone https://github.com/Alexays/Waybar
cd Waybar
git checkout $tag
meson setup build -Dtests=disabled
ninja -C build
sudo ninja -C build install
if [ $? -ne 0 ]; then
    cd ..
    rm -rf Waybar
    exit 1
fi

cd ..
rm -rf Waybar
