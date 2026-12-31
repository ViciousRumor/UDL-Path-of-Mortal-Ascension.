#!/bin/sh
# Builds the file to upload to CurseForge: a .zip holding only the UDLBlackLedger folder, as the
# CurseForge app expects. The install guide and the Windows inbox helper stay out of it; the guide's
# content goes on the project page.
set -e
cd "$(dirname "$0")/.."
version=$(sed -n 's/^## Version: //p' addon/UDLBlackLedger/UDLBlackLedger.toc | tr -d '\r')
out="dist/UDLBlackLedger-$version.zip"
mkdir -p dist
rm -f "$out"
(cd addon && zip -qr "../$out" UDLBlackLedger -x '*.DS_Store' -x '*/.*' -x 'UDLBlackLedger/Watch-Inbox.ps1' -x 'UDLBlackLedger/Start-Inbox.cmd')
echo "$out"
