# inst.sh V OLDSHA OLDVER -> prints the PowerShell script for the install
V=$1; OLD=$2; OV=$3; cd $SP/w$V; SHA=$(git rev-parse HEAD)
F=$(git diff --name-only --diff-filter=d $OLD HEAD -- addon/UDLBlackLedger | sort)
W=$(for f in $F; do sha256sum $f | cut -d' ' -f1; done | tr -d '\n' | sha256sum | cut -d' ' -f1)
L=$(echo "$F" | sed 's|addon/UDLBlackLedger/||' | paste -sd,)
cat <<P
\$ErrorActionPreference = 'Stop'
\$root = 'E:\\World of Warcraft\\_forever_\\Interface\\AddOns\\UDLBlackLedger'
\$sha = '$SHA'; \$want = '$W'; \$old = '$OV'
\$files = '$L' -split ','
if (-not ((Get-Content -LiteralPath "\$root\\UDLBlackLedger.toc" -Raw) -match "(?m)^## Version: \$([regex]::Escape(\$old))")) { throw 'Another version is installed' }
\$rb = Join-Path \$root "Rollback-\$old"
if (Test-Path -LiteralPath \$rb) { throw 'The rollback folder exists' }
\$in = Join-Path \$rb 'incoming'
New-Item -ItemType Directory -Path \$in | Out-Null
\$all = ''
foreach (\$f in \$files) {
  \$to = Join-Path \$in \$f; \$dir = Split-Path \$to; if (-not (Test-Path -LiteralPath \$dir)) { New-Item -ItemType Directory -Path \$dir | Out-Null }
  & curl.exe -s -f --retry 5 --retry-all-errors -o \$to "https://raw.githubusercontent.com/ViciousRumor/UDL-Path-of-Mortal-Ascension./\$sha/addon/UDLBlackLedger/\$f"
  if (\$LASTEXITCODE -ne 0) { throw "Download failed: \$f" }
  \$all += (Get-FileHash -Algorithm SHA256 -LiteralPath \$to).Hash.ToLower()
}
\$h = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::ASCII.GetBytes(\$all))).Replace('-', '').ToLower()
if (\$h -ne \$want) { throw "Checksum differs: \$h" }
foreach (\$f in \$files) {
  \$now = Join-Path \$root \$f
  if (Test-Path -LiteralPath \$now) { \$b = Join-Path \$rb \$f; \$d = Split-Path \$b; if (-not (Test-Path -LiteralPath \$d)) { New-Item -ItemType Directory -Path \$d | Out-Null }; Copy-Item -LiteralPath \$now -Destination \$b }
}
foreach (\$f in \$files) { \$now = Join-Path \$root \$f; \$d = Split-Path \$now; if (-not (Test-Path -LiteralPath \$d)) { New-Item -ItemType Directory -Path \$d | Out-Null }; Copy-Item -LiteralPath (Join-Path \$in \$f) -Destination \$now -Force }
Set-Content -LiteralPath (Join-Path \$rb 'ROLLBACK.txt') -Encoding utf8 -Value "Files of \$old. Copy them over the addon folder to go back. New files may stay."
"Verified \$h"; (Get-Content -LiteralPath "\$root\\UDLBlackLedger.toc" | Select-String '^## Version').Line
P
