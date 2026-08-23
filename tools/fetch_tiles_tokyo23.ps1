# 抓取东京23区离线底图瓦片（z10–15，bbox [139.559, 35.528, 139.918, 35.818]）
# 输出拍平为 assets/tiles/{z}_{x}_{y}.png（与 BundledTileProvider 约定一致）
# 用法：powershell -File tools/fetch_tiles_tokyo23.ps1

$ErrorActionPreference = 'Stop'
$baseUrl = 'https://tile.openstreetmap.de/{z}/{x}/{y}.png'
$outDir = Join-Path $PSScriptRoot '..\assets\tiles'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$west = 139.559; $south = 35.528; $east = 139.918; $north = 35.818
$minZ = 10; $maxZ = 15

function LonToX([double]$lon, [int]$z) { return [math]::Floor(($lon + 180.0) / 360.0 * [math]::Pow(2, $z)) }
function LatToY([double]$lat, [int]$z) {
  $rad = $lat * [math]::PI / 180.0
  return [math]::Floor((1.0 - [math]::Log([math]::Tan($rad) + 1.0 / [math]::Cos($rad)) / [math]::PI) / 2.0 * [math]::Pow(2, $z))
}

$total = 0
$failed = 0
for ($z = $minZ; $z -le $maxZ; $z++) {
  $x0 = [int](LonToX $west $z); $x1 = [int](LonToX $east $z)
  $y0 = [int](LatToY $north $z); $y1 = [int](LatToY $south $z)
  "z$z : x[$x0-$x1] y[$y0-$y1] => $((($x1-$x0+1))*($y1-$y0+1)) tiles"
  for ($x = $x0; $x -le $x1; $x++) {
    for ($y = $y0; $y -le $y1; $y++) {
      $name = "${z}_${x}_${y}.png"
      $path = Join-Path $outDir $name
      if (Test-Path $path) { $total++; continue }
      $url = $baseUrl.Replace('{z}', $z).Replace('{x}', $x).Replace('{y}', $y)
      try {
        Invoke-WebRequest -Uri $url -OutFile $path -TimeoutSec 20 -UseBasicParsing
        $total++
      } catch {
        $failed++
        Write-Warning "FAILED $url : $($_.Exception.Message)"
      }
      Start-Sleep -Milliseconds 60
    }
  }
}
"done: $total tiles ok, $failed failed"
