# Draws the property's site plan as a blueprint-style SVG. The numbers match
# scenes/levels/property/property.tscn (metres); update both together. North is up
# (-Z in the game); the house's front door faces south (+Z).
#   powershell -File scripts/tools/site_svg.ps1 <out-folder>
param([string]$OutDir = ".")

$K = 1.9            # pixels per metre
$ORIGIN_X = -300; $ORIGIN_Z = -320; $SPAN = 680
$BG = "#10284a"; $WALL = "#e3ecfb"; $THIN = "#8fb2e6"; $TEXT = "#eef4ff"; $SUB = "#a9c3ea"; $AMBER = "#f2b544"

function Round-Px($v) { [math]::Round($v, 1) }
function Get-X($x) { Round-Px (($x - $ORIGIN_X) * $K) }
function Get-Y($z) { Round-Px (($z - $ORIGIN_Z) * $K) }

function Rect($x0, $z0, $x1, $z1, $stroke = $WALL, $width = 2.5, $fill = "none", $extra = "") {
    "<rect x='$(Get-X $x0)' y='$(Get-Y $z0)' width='$(Round-Px (($x1-$x0)*$K))' height='$(Round-Px (($z1-$z0)*$K))' fill='$fill' stroke='$stroke' stroke-width='$width' $extra/>"
}
function Circle($x, $z, $r, $stroke = $WALL, $width = 2, $fill = "none") {
    "<circle cx='$(Get-X $x)' cy='$(Get-Y $z)' r='$(Round-Px ($r*$K))' fill='$fill' stroke='$stroke' stroke-width='$width'/>"
}
function Line($points, $stroke, $width, $extra = "") {
    $d = ($points | ForEach-Object { "$(Get-X $_[0]) $(Get-Y $_[1])" }) -join " L"
    "<path d='M$d' fill='none' stroke='$stroke' stroke-width='$width' stroke-linejoin='round' stroke-linecap='round' $extra/>"
}
function Label($x, $z, $text, $size = 15, $color = $TEXT, $font = "Barlow Condensed, sans-serif", $weight = "600") {
    "<text x='$(Get-X $x)' y='$(Get-Y $z)' text-anchor='middle' font-family='$font' font-weight='$weight' font-size='$size' letter-spacing='1' fill='$color'>$text</text>"
}
function Small($x, $z, $text, $color = $SUB) { Label $x $z $text 11 $color "IBM Plex Mono, monospace" "400" }

$s = "<defs>"
$s += "<pattern id='trees' width='18' height='18' patternUnits='userSpaceOnUse'><circle cx='5' cy='5' r='4' fill='none' stroke='$THIN' stroke-width='1'/><circle cx='14' cy='13' r='3.2' fill='none' stroke='$THIN' stroke-width='1'/><circle cx='5' cy='5' r='0.8' fill='$THIN'/><circle cx='14' cy='13' r='0.8' fill='$THIN'/></pattern>"
$s += "<pattern id='grass' width='10' height='10' patternUnits='userSpaceOnUse'><path d='M2 9 L3 3 M5 9 L5 2 M8 9 L7 4' stroke='$THIN' stroke-width='0.8'/></pattern>"
$s += "</defs>"
$s += "<rect x='0' y='0' width='$(Round-Px ($SPAN*$K))' height='$(Round-Px ($SPAN*$K))' fill='$BG'/>"

# Forest: everything between the boundary and the clearing.
$s += "<path fill-rule='evenodd' fill='url(#trees)' stroke='none' d='M$(Get-X (-290)) $(Get-Y (-310)) H$(Get-X 370) V$(Get-Y 350) H$(Get-X (-290)) Z M$(Get-X (-170)) $(Get-Y (-140)) V$(Get-Y 230) H$(Get-X 250) V$(Get-Y (-140)) Z'/>"
$s += Rect (-170) (-140) 250 230 $THIN 1.2 "none" "stroke-dasharray='10 6'"
$s += Rect (-215) (-185) 295 275 $WALL 2 "none" "stroke-dasharray='3 5'"
$s += Label 40 (-225) "THE WOODS" 30 $TEXT
$s += Small 40 (-210) "DENSE, DARK, DEEPEST BEHIND THE HOUSE"
$s += Label (-230) 20 "WOODS" 22 $TEXT
$s += Label 310 20 "WOODS" 22 $TEXT
$s += Small 40 (-191) "BOUNDARY: THE WOODS GO ON, YOU CANNOT LEAVE"

# Tall grass field.
$s += Rect 88 20 235 215 $THIN 1.5 "url(#grass)"
$s += "<rect x='$(Get-X 128)' y='$(Get-Y 100)' width='$(Round-Px (68*$K))' height='$(Round-Px (40*$K))' fill='$BG'/>"
$s += Label 161.5 117 "TALL GRASS" 24 $TEXT
$s += Small 161.5 128 "2.4 M HIGH, YOU CANNOT SEE THROUGH"
$s += Small 161.5 136 "147 x 195 M"

# Orchard: a grid of fruit trees.
for ($x = -150; $x -le -60; $x += 9) { for ($z = 80; $z -le 205; $z += 9) { $s += Circle $x $z 2.6 $THIN 1 } }
$s += "<rect x='$(Get-X (-134))' y='$(Get-Y 132)' width='$(Round-Px (58*$K))' height='$(Round-Px (22*$K))' fill='$BG'/>"
$s += Label (-105) 144 "ORCHARD" 20 $TEXT
$s += Small (-105) 151 "OLD APPLE TREES"

# Old pasture (open ground).
$s += Label (-110) (-50) "OLD PASTURE" 18 $SUB
$s += Small (-110) (-40) "OPEN, OVERGROWN"

# Roads.
$drive = @(@(28.5, 73), @(28.5, 226), @(28.5, 350))
$service = @(@(41, 63), @(72, 55), @(74, 10), @(80, -30), @(104, -55))
$spur = @(@(17, 63), @(-5, 67), @(-34, 67), @(-34, 60))
foreach ($r in @(@($drive, 6), @($service, 4.5), @($spur, 4.5))) {
    $s += Line $r[0] $THIN ($r[1] * $K) "opacity='0.35'"
    $s += Line $r[0] $THIN 1 "stroke-dasharray='6 4'"
}
$s += Circle 28.5 60 13 $THIN (6 * $K)
$s += "<circle cx='$(Get-X 28.5)' cy='$(Get-Y 60)' r='$(Round-Px (13*$K))' fill='none' stroke='$BG' stroke-width='$(Round-Px (5*$K))' opacity='0.65'/>"
$s += "<g transform='rotate(-90 $(Get-X 22) $(Get-Y 150))'>$(Small 22 150 'GRAVEL DRIVEWAY')</g>"
$s += "<g transform='rotate(-90 $(Get-X 22) $(Get-Y 290))'>$(Small 22 290 'TO THE COUNTY ROAD')</g>"
$s += "<g transform='rotate(-80 $(Get-X 68) $(Get-Y (-5)))'>$(Small 68 (-5) 'SERVICE ROAD')</g>"
# The gate.
$s += Line @(@(24.5, 226), @(32.5, 226)) $AMBER 4
$s += Small 46 230 "LOCKED GATE" $AMBER

# House and porch.
$s += Rect (-7.3) 7.3 64.4 39.5 $THIN 1.2 "none" "stroke-dasharray='6 4'"
$s += Rect 0 0 57.06 32.19 $WALL 3 $BG
$s += Label 28.5 14 "FARMHOUSE" 20 $TEXT
$s += Small 28.5 22 "57 x 32 M, CELLAR BELOW"
$s += Small 28.5 37 "FRONT DOOR (NEVER OPENS)"
# The guest's car.
$s += Rect 33 63.7 34.9 68.3 $WALL 1.5 $BG
$s += Small 48 72 "YOUR CAR"

# Garage.
$s += Rect (-42) 45.5 (-26) 58.5 $WALL 3 $BG
$s += Label (-34) 52 "GARAGE" 16 $TEXT
$s += Small (-34) 42 "DETACHED, 2 CARS"

# Well.
$s += Circle 150 135 4.2 $THIN 1 $BG
$s += Circle 150 135 1.2 $WALL 2
$s += Small 150 143 "WELL, IN A CLEARING"

# Barn and silo.
$s += Rect 106 (-65) 138 (-45) $WALL 3 $BG
$s += Line @(@(106, -58), @(106, -52)) $BG 5
$s += Label 122 (-54) "BARN" 18 $TEXT
$s += Small 122 (-48) "32 x 20 M"
$s += Circle 148 (-42) 4.5 $WALL 3 $BG
$s += Small 148 (-32) "SILO"

# Windmill.
$s += Rect 67.5 (-102.5) 72.5 (-97.5) $WALL 2 $BG
$s += Line @(@(66, -100), @(74, -100)) $THIN 1.2
$s += Small 70 (-108) "WINDMILL"

# The hidden passage from the cellar.
$s += Line @(@(57, 22.3), @(80.4, 22.3)) $AMBER 3 "stroke-dasharray='8 5'"
$s += Line @(@(80.4, 22.3), @(100, 26), @(124, 40)) $AMBER 1.5 "stroke-dasharray='3 5'"
$s += Small 112 18 "TUNNEL ?" $AMBER
$s += Small 112 10 "FROM THE CELLAR, DOWNWARD" $AMBER

# North arrow and scale bar.
$s += "<g transform='translate($(Get-X 330) $(Get-Y (-280)))'><path d='M0 -22 L9 12 L0 5 L-9 12 Z' fill='$WALL'/><text x='0' y='32' text-anchor='middle' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='16' fill='$TEXT'>N</text></g>"
$sx = Get-X 230; $sy = Get-Y 335
$s += "<g stroke='$WALL' stroke-width='2'><line x1='$sx' y1='$sy' x2='$(Round-Px ($sx + 100*$K))' y2='$sy'/><line x1='$sx' y1='$(Round-Px ($sy-6))' x2='$sx' y2='$(Round-Px ($sy+6))'/><line x1='$(Round-Px ($sx + 50*$K))' y1='$(Round-Px ($sy-4))' x2='$(Round-Px ($sx + 50*$K))' y2='$(Round-Px ($sy+4))'/><line x1='$(Round-Px ($sx + 100*$K))' y1='$(Round-Px ($sy-6))' x2='$(Round-Px ($sx + 100*$K))' y2='$(Round-Px ($sy+6))'/></g>"
$s += "<text x='$(Round-Px ($sx + 50*$K))' y='$(Round-Px ($sy-10))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='11' fill='$TEXT'>100 M</text>"

$size = Round-Px ($SPAN * $K)
"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 $size $size' width='$size' height='$size' role='img' aria-label='Site plan'>$s</svg>" | Out-File -Encoding utf8 (Join-Path $OutDir "site.svg")
"done"
