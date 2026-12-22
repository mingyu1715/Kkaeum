#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -f App/KkaeumHelper.bin ]]; then ./build-helper.sh; fi
xcrun swiftc -target arm64-apple-macosx27.0 -module-cache-path .build/ModuleCache -parse-as-library \
    Shared/{PowerState,HelperProtocol}.swift App/{HelperIdentity,HelperClient,PowerController,ScreenSaver}.swift \
    Tests/Checks.swift -o .build/checks
.build/checks
xcrun swiftc -target arm64-apple-macosx27.0 -module-cache-path .build/ModuleCache -parse-as-library \
    App/ScreenSaver.swift Tests/ScreenSaverChecks.swift -o .build/ScreenSaverChecks
.build/ScreenSaverChecks
