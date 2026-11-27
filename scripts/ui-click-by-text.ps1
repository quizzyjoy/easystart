# ui-click-by-text.ps1 —— 按布局树文本定位并点击（HarmonyOS devecocli ui）
#
# 为什么不用截图目测坐标：不同设备形态（phone/fold/widefold/2in1）分辨率与密度不同，
# 目测换算会漂；`devecocli ui layout` 给出的 bounds 是设备像素，取中心即可稳定命中。
# 用法：
#   ./ui-click-by-text.ps1 -Device 127.0.0.1:5559 -Text "学习"
#   ./ui-click-by-text.ps1 -Device 127.0.0.1:5559 -Text "开发提效" -Index 1
param(
  [Parameter(Mandatory = $true)][string]$Device,
  [Parameter(Mandatory = $true)][string]$Text,
  [int]$Index = 0,
  [switch]$ListOnly
)

$ErrorActionPreference = 'Continue'
$raw = (devecocli ui layout --device $Device 2>&1 | Out-String)
if ($raw -match 'error|failed') {
  Write-Output "LAYOUT_FAILED: $($raw.Substring(0, [Math]::Min(160, $raw.Length)))"
  exit 1
}

# 布局行形如：`    Text [75,340,357,450] "趣开发"` / `    Button [2024,146,2149,271] clickable`
$hits = @()
foreach ($ln in ($raw -split "`r?`n")) {
  $m = [regex]::Match($ln, '\[(\d+),(\d+),(\d+),(\d+)\]')
  if (-not $m.Success) { continue }
  if ($ln -notmatch [regex]::Escape($Text)) { continue }
  $x1 = [int]$m.Groups[1].Value
  $y1 = [int]$m.Groups[2].Value
  $x2 = [int]$m.Groups[3].Value
  $y2 = [int]$m.Groups[4].Value
  $hits += [pscustomobject]@{
    Line = $ln.Trim()
    Cx   = [int](($x1 + $x2) / 2)
    Cy   = [int](($y1 + $y2) / 2)
    W    = ($x2 - $x1)
    H    = ($y2 - $y1)
  }
}

if ($hits.Count -eq 0) {
  Write-Output "NOT_FOUND: '$Text'"
  exit 2
}

if ($ListOnly) {
  $hits | ForEach-Object { "HIT cx=$($_.Cx) cy=$($_.Cy) w=$($_.W) h=$($_.H) :: $($_.Line)" }
  exit 0
}

if ($Index -ge $hits.Count) { $Index = 0 }
$h = $hits[$Index]
devecocli ui click $h.Cx $h.Cy --device $Device 2>&1 | Out-Null
Write-Output "CLICKED '$Text' #$Index at ($($h.Cx),$($h.Cy)) size=$($h.W)x$($h.H) of $($hits.Count) hits"
