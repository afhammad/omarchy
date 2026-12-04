#!/bin/bash

# The icon index behind app icons, as the app library builds it from its scan:
# see fixtures/app-icon-index. The scan only reads the fixture's HOME and an
# empty data dir, so it stays fast and blind to the icons this machine has.

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

require_quickshell "app icon index"

qml_fixture_scratch
mkdir -p "$QML_FIXTURE_TMP/home/.local/share/icons/hicolor/48x48/apps" "$QML_FIXTURE_TMP/data"
touch "$QML_FIXTURE_TMP/home/.local/share/icons/hicolor/48x48/apps/fixture-first.svg"

XDG_DATA_DIRS="$QML_FIXTURE_TMP/data" \
  run_qml_fixture app-icon-index "rescans keep an unchanged icon index and pick up added icons" services Commons Ui
