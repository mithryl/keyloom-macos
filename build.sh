#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p .build
clang -Wall -O2 -c Sources/Link.c -o .build/Link.o
common=(-module-cache-path .build/modules -import-objc-header Sources/Link.h Sources/{Board,Keys,CSTM65,DropModel,Apply}.swift .build/Link.o -framework IOKit -lz)
case "${1:-app}" in
    test) swiftc "${common[@]}" Tests/Test.swift Tests/DropModels.swift -o .build/test && .build/test ;;
    probe) swiftc "${common[@]}" Tests/Probe.swift -o .build/probe && .build/probe ;;
    app)
        bundle=${BUNDLE:-.build/Keyloom.app}
        mkdir -p "$bundle/Contents/"{MacOS,Resources}
        mkdir -p .build/Keyloom.iconset
        swift -module-cache-path .build/modules Sources/Icon.swift
        iconutil -c icns .build/Keyloom.iconset -o "$bundle/Contents/Resources/Keyloom.icns"
        cp Info.plist "$bundle/Contents/"
        swiftc -O -whole-module-optimization "${common[@]}" Sources/{App,Editor}.swift -o "$bundle/Contents/MacOS/Keyloom"
        codesign --force --sign - "$bundle"
        codesign --verify --strict "$bundle"
        ;;
    *) exit 2 ;;
esac
