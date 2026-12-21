# Draws the farmhouse floor plans as blueprint-style SVG from the same plan
# numbers (in feet) the house scenes were first built from. Writes one SVG per
# floor into the folder given as the first argument.
#   powershell -File scripts/tools/blueprint_svg.ps1 <out-folder>
#
# The layout is drawn in plan feet and labelled
# at the grown size ($GROW = 1.6; 1 plan ft = 0.7315 m in the game). Doors and windows keep real sizes, so
# they are drawn at width / $GROW. Wide openings grow with the walls.
param([string]$OutDir = ".")

$GROW = 1.6           # the layout's growth over the concept board
$S = 10             # pixels per plan foot
$BG = "#10284a"     # paper
$WALL = "#e3ecfb"   # walls
$THIN = "#8fb2e6"   # stairs, swings, dimensions
$TEXT = "#eef4ff"
$SUB = "#a9c3ea"
$AMBER = "#f2b544"  # cellar door, the hole, hidden passage

function Round-Px($v) { [math]::Round($v, 2) }
function Format-Feet($v) { $ft = [math]::Floor($v); $in = [math]::Round(($v - $ft) * 12); if ($in -eq 12) { $ft += 1; $in = 0 }; "$ft'-$in&quot;" }

function Room($name, $x, $y, $w, $d, [switch]$NoDims, [double]$Size = 14) {
    $o = "<rect x='$(Round-Px ($x*$S))' y='$(Round-Px ($y*$S))' width='$(Round-Px ($w*$S))' height='$(Round-Px ($d*$S))' fill='none' stroke='$WALL' stroke-width='3'/>"
    if ($name) {
        $cx = Round-Px (($x + $w / 2) * $S); $cy = Round-Px (($y + $d / 2) * $S)
        $o += "<text x='$cx' y='$cy' text-anchor='middle' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='$Size' letter-spacing='1' fill='$TEXT'>$name</text>"
        if (-not $NoDims) {
            $o += "<text x='$cx' y='$(Round-Px ($cy + 16))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='11' fill='$SUB'>$(Format-Feet ($w*$GROW)) x $(Format-Feet ($d*$GROW))</text>"
        }
    }
    $o
}

# A door: $w is its real width in feet. An opening ("open"): $w is in plan feet.
function Door($x, $y, $axis, $w, $kind = "door") {
    $c = if ($kind -eq "accent") { $AMBER } else { $THIN }
    if ($kind -ne "open") { $w = $w / $GROW }
    if ($axis -eq "v") {
        $o = "<rect x='$(Round-Px ($x*$S-4))' y='$(Round-Px (($y-$w/2)*$S))' width='8' height='$(Round-Px ($w*$S))' fill='$BG'/>"
        if ($kind -ne "open") {
            $hx = $x * $S; $hy = ($y - $w / 2) * $S; $r = $w * $S
            $o += "<path d='M$(Round-Px $hx) $(Round-Px $hy) L$(Round-Px ($hx+$r)) $(Round-Px $hy) A$(Round-Px $r) $(Round-Px $r) 0 0 1 $(Round-Px $hx) $(Round-Px ($hy+$r))' fill='none' stroke='$c' stroke-width='1.2'/>"
        }
    } else {
        $o = "<rect x='$(Round-Px (($x-$w/2)*$S))' y='$(Round-Px ($y*$S-4))' width='$(Round-Px ($w*$S))' height='8' fill='$BG'/>"
        if ($kind -ne "open") {
            $hx = ($x - $w / 2) * $S; $hy = $y * $S; $r = $w * $S
            $o += "<path d='M$(Round-Px $hx) $(Round-Px $hy) L$(Round-Px $hx) $(Round-Px ($hy+$r)) A$(Round-Px $r) $(Round-Px $r) 0 0 0 $(Round-Px ($hx+$r)) $(Round-Px $hy)' fill='none' stroke='$c' stroke-width='1.2'/>"
        }
    }
    $o
}

# A window: $w is its real width in feet. Drawn as the classic double line.
function Window($x, $y, $axis, $w) {
    $w = $w / $GROW
    if ($axis -eq "v") {
        $y1 = Round-Px (($y - $w / 2) * $S); $y2 = Round-Px (($y + $w / 2) * $S); $xx = $x * $S
        "<rect x='$(Round-Px ($xx-4))' y='$y1' width='8' height='$(Round-Px ($w*$S))' fill='$BG'/><path d='M$(Round-Px ($xx-3)) $y1 V$y2 M$(Round-Px ($xx+3)) $y1 V$y2 M$(Round-Px ($xx-4)) $y1 H$(Round-Px ($xx+4)) M$(Round-Px ($xx-4)) $y2 H$(Round-Px ($xx+4))' stroke='$WALL' stroke-width='1.2'/>"
    } else {
        $x1 = Round-Px (($x - $w / 2) * $S); $x2 = Round-Px (($x + $w / 2) * $S); $yy = $y * $S
        "<rect x='$x1' y='$(Round-Px ($yy-4))' width='$(Round-Px ($w*$S))' height='8' fill='$BG'/><path d='M$x1 $(Round-Px ($yy-3)) H$x2 M$x1 $(Round-Px ($yy+3)) H$x2 M$x1 $(Round-Px ($yy-4)) V$(Round-Px ($yy+4)) M$x2 $(Round-Px ($yy-4)) V$(Round-Px ($yy+4))' stroke='$WALL' stroke-width='1.2'/>"
    }
}

function Mark($x, $y, $axis, $w) {
    if ($axis -eq "v") { "<rect x='$(Round-Px ($x*$S-4))' y='$(Round-Px (($y-$w/2)*$S))' width='8' height='$(Round-Px ($w*$S))' fill='$AMBER'/>" }
    else { "<rect x='$(Round-Px (($x-$w/2)*$S))' y='$(Round-Px ($y*$S-4))' width='$(Round-Px ($w*$S))' height='8' fill='$AMBER'/>" }
}

function Treads($x, $y, $w, $d, $n, $along) {
    $o = "<rect x='$(Round-Px ($x*$S))' y='$(Round-Px ($y*$S))' width='$(Round-Px ($w*$S))' height='$(Round-Px ($d*$S))' fill='none' stroke='$THIN' stroke-width='1.2'/>"
    for ($i = 1; $i -lt $n; $i++) {
        if ($along -eq "y") { $yy = Round-Px (($y + $d * $i / $n) * $S); $o += "<line x1='$(Round-Px ($x*$S))' y1='$yy' x2='$(Round-Px (($x+$w)*$S))' y2='$yy' stroke='$THIN' stroke-width='0.8'/>" }
        else { $xx = Round-Px (($x + $w * $i / $n) * $S); $o += "<line x1='$xx' y1='$(Round-Px ($y*$S))' x2='$xx' y2='$(Round-Px (($y+$d)*$S))' stroke='$THIN' stroke-width='0.8'/>" }
    }
    $o
}

# Dimension lines: the label is the grown length, plus an optional suffix.
function DimH($x1, $x2, $y, $suffix = "") {
    $a = Round-Px ($x1*$S); $b = Round-Px ($x2*$S); $yy = Round-Px ($y*$S); $label = "$(Format-Feet (($x2-$x1)*$GROW))$suffix"
    "<g stroke='$THIN' stroke-width='1'><line x1='$a' y1='$yy' x2='$b' y2='$yy'/><line x1='$a' y1='$(Round-Px ($yy-6))' x2='$a' y2='$(Round-Px ($yy+6))'/><line x1='$b' y1='$(Round-Px ($yy-6))' x2='$b' y2='$(Round-Px ($yy+6))'/></g><text x='$(Round-Px (($a+$b)/2))' y='$(Round-Px ($yy-6))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='12' fill='$TEXT'>$label</text>"
}

function DimV($y1, $y2, $x) {
    $a = Round-Px ($y1*$S); $b = Round-Px ($y2*$S); $xx = Round-Px ($x*$S); $m = Round-Px (($a+$b)/2); $label = Format-Feet (($y2-$y1)*$GROW)
    "<g stroke='$THIN' stroke-width='1'><line x1='$xx' y1='$a' x2='$xx' y2='$b'/><line x1='$(Round-Px ($xx-6))' y1='$a' x2='$(Round-Px ($xx+6))' y2='$a'/><line x1='$(Round-Px ($xx-6))' y1='$b' x2='$(Round-Px ($xx+6))' y2='$b'/></g><text x='$(Round-Px ($xx-8))' y='$m' text-anchor='middle' transform='rotate(-90 $(Round-Px ($xx-8)) $m)' font-family='IBM Plex Mono, monospace' font-size='12' fill='$TEXT'>$label</text>"
}

function Note($x, $y, $text, [double]$Size = 11, $color = $SUB) {
    "<text x='$(Round-Px ($x*$S))' y='$(Round-Px ($y*$S))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='$Size' fill='$color'>$text</text>"
}

function Rotated($x, $y, $text, [double]$Size = 13) {
    $px = Round-Px ($x*$S); $py = Round-Px ($y*$S)
    "<text x='$px' y='$py' text-anchor='middle' transform='rotate(-90 $px $py)' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='$Size' letter-spacing='1' fill='$TEXT'>$text</text>"
}

function Svg($minx, $miny, $w, $d, $label, $body) {
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='$(Round-Px ($minx*$S)) $(Round-Px ($miny*$S)) $(Round-Px ($w*$S)) $(Round-Px ($d*$S))' width='$(Round-Px ($w*$S))' height='$(Round-Px ($d*$S))' role='img' aria-label='$label'>$body</svg>"
}

# --- Main floor --------------------------------------------------------------
$g = ""
$g += "<path d='M-100 100 V540 H880 V100 H780 M0 100 H-100' fill='none' stroke='$THIN' stroke-width='1.2' stroke-dasharray='8 5'/>"
$g += "<rect x='0' y='0' width='780' height='440' fill='$BG' stroke='none'/>"
$g += Room "STUDY" 0 0 14 16
$g += Room "POWDER" 14 0 8 8 -NoDims -Size 12
$g += Room "COATS" 14 8 8 8 -NoDims -Size 12
$g += Room "" 22 0 10 16
$g += Rotated 27 8 "BACK HALL" 14
$g += Room "DINING ROOM" 32 0 20 16
$g += Room "KITCHEN" 52 0 26 16
$g += Room "GREAT ROOM" 0 16 30 28 -Size 18
$g += Room "ENTRANCE HALL" 30 16 24 28 -Size 16
$g += Room "" 54 16 8 28
$g += Rotated 56.5 33 "REAR HALL" 14
$g += Room "PANTRY" 62 16 10 8 -Size 12
$g += Room "BROOM" 72 16 6 8 -NoDims -Size 11
$g += Room "LAUNDRY" 62 24 16 8 -Size 12
$g += Room "MUDROOM" 62 32 16 12
$g += Treads 59 21 3 15 15 "y"
$g += Treads 30 16 4 14 28 "y"
$g += Treads 50 16 4 14 28 "y"
$g += Note 32 31.6 "UP" 11 $TEXT
$g += Note 52 31.6 "UP" 11 $TEXT
$g += Note 42 23 "STAIRS UP BOTH SIDES" 10
$g += Note 42 25 "OPEN TO GREAT ROOM, DINING, REAR HALL" 9
$g += Note 60.5 37.5 "DN" 10 $TEXT
foreach ($d in @(
    @(42,44,"h",6), @(27,0,"h",3), @(22,4,"v",3), @(22,12,"v",3), @(7,16,"h",3),
    @(67,16,"h",3), @(75,16,"h",2.5), @(62,40,"v",3), @(70,32,"h",3), @(78,38,"v",3))) {
    $g += Door $d[0] $d[1] $d[2] $d[3]
}
foreach ($d in @(@(30,37,"v",13), @(42,16,"h",15), @(52,8,"v",14), @(32,8,"v",14), @(27,16,"h",8), @(56.75,16,"h",4.5), @(54,37,"v",12))) { $g += Door $d[0] $d[1] $d[2] $d[3] "open" }
foreach ($w in @(@(7,0,"h",3.5), @(0,8,"v",3.5), @(38,0,"h",3.5), @(46,0,"h",3.5), @(58,0,"h",3.5), @(70,0,"h",3.5), @(78,8,"v",3.5),
    @(0,24,"v",3.5), @(0,36,"v",3.5), @(8,44,"h",3.5), @(22,44,"h",3.5), @(35.5,44,"h",3), @(48.5,44,"h",3), @(78,28,"v",3), @(70,44,"h",3.5))) {
    $g += Window $w[0] $w[1] $w[2] $w[3]
}
$g += Mark 60.5 20 "h" (3 / $GROW)
$g += Note 39 51 "WRAPAROUND PORCH" 12 $SUB
$g += DimH 0 78 (-4)
$g += DimV 0 44 (-14)
$g += DimH (-10) 88 57 " WITH PORCH"
Svg (-16) (-7) 106 66 "Main floor plan" $g | Out-File -Encoding utf8 (Join-Path $OutDir "main.svg")

# --- Upper floor -------------------------------------------------------------
$u = "<rect x='0' y='0' width='780' height='440' fill='$BG'/>"
$u += Room "CHILD'S ROOM" 0 0 10 14 -Size 12
$u += Room "YOUR ROOM" 10 0 14 14
$u += Room "" 6 0 4 5
$u += Room "" 10 0 4 5
$u += Room "HALL BATH" 24 0 8 8 -NoDims -Size 12
$u += Room "LINEN" 52 0 8 6 -NoDims -Size 11
$u += Room "LEFT HALL" 0 14 24 8 -NoDims
$u += Room "BEDROOM 1" 0 22 24 22
$u += Room "CLOSET" 0 22 8 5 -NoDims -Size 11
$u += Room "BATH" 16 22 8 10 -NoDims -Size 12
$u += Room "BEDROOM 3" 60 0 18 14
$u += Room "CLOSET" 70 0 8 5 -NoDims -Size 11
$u += Room "RIGHT HALL" 60 14 18 8 -NoDims
$u += Room "BEDROOM 4" 60 22 18 22
$u += Room "CLOSET" 70 22 8 5 -NoDims -Size 11
$u += Room "BATH" 60 22 8 10 -NoDims -Size 12
$u += "<path d='M320 0 H520 M240 440 H600' stroke='$WALL' stroke-width='3'/>"
$u += "<path d='M340 160 H500 M300 160 V440 M540 160 V440' stroke='$WALL' stroke-width='5'/>"
$u += "<rect x='300' y='160' width='240' height='280' fill='none' stroke='$THIN' stroke-width='1' stroke-dasharray='6 5'/>"
$u += Treads 30 16 4 14 28 "y"
$u += Treads 50 16 4 14 28 "y"
$u += Note 42 9 "UPPER LANDING" 14 $TEXT
$u += Note 42 10.8 "$(Format-Feet (28*$GROW)) x $(Format-Feet (16*$GROW))" 11
$u += "<rect x='400' y='10' width='40' height='30' fill='none' stroke='$THIN' stroke-width='1' stroke-dasharray='4 3'/>"
$u += Note 42 2.5 "ATTIC" 9
$u += Note 42 33 "OPEN TO" 12
$u += Note 42 34.6 "ENTRANCE HALL BELOW" 12
$u += Rotated 27 30 "GALLERY"
$u += Rotated 57 30 "GALLERY"
foreach ($d in @(@(24,11.5,"v",3), @(28,8,"h",3), @(56,6,"h",3), @(5,14,"h",3), @(12,22,"h",3), @(16,27,"v",3), @(4,27,"h",3),
    @(60,10,"v",3), @(74,5,"h",3), @(69,22,"h",3), @(68,27,"v",3), @(74,27,"h",3), @(12,5,"h",2.5), @(8,5,"h",2.5))) {
    $u += Door $d[0] $d[1] $d[2] $d[3]
}
foreach ($d in @(@(24,18,"v",6), @(60,18,"v",6))) { $u += Door $d[0] $d[1] $d[2] $d[3] "open" }
foreach ($w in @(@(3,0,"h",3), @(0,9,"v",3), @(19,0,"h",3.5), @(28,0,"h",2.5), @(38,0,"h",3.5), @(46,0,"h",3.5), @(65,0,"h",3.5), @(78,9,"v",3.5),
    @(0,34,"v",3.5), @(0,40,"v",3.5), @(6,44,"h",3.5), @(18,44,"h",3.5), @(36,44,"h",3.5), @(48,44,"h",3.5), @(66,44,"h",3.5), @(74,44,"h",3.5), @(78,36,"v",3.5))) {
    $u += Window $w[0] $w[1] $w[2] $w[3]
}
$u += Mark 10 2.5 "v" 0.82
$u += DimH 0 78 (-4)
$u += DimV 0 44 (-6)
Svg (-8) (-7) 90 53 "Upper floor plan" $u | Out-File -Encoding utf8 (Join-Path $OutDir "upper.svg")

# --- Cellar ------------------------------------------------------------------
$c = "<rect x='0' y='0' width='780' height='440' fill='$BG'/>"
$c += Room "" 0 0 78 44
$c += Room "STORAGE" 0 0 17 14
$c += Room "WORKSHOP" 0 28 18 16
$c += Room "ROOT CELLAR" 18 10 32 24 -Size 16
$c += Room "MECHANICAL" 58 0 14 12
$c += "<rect x='660' y='160' width='120' height='120' fill='$BG' stroke='$WALL' stroke-width='3'/><path d='M660 160 L780 280 M780 160 L660 280' stroke='$THIN' stroke-width='1'/>"
$c += Note 72 23 "BRICKED UP" 12 $TEXT
$c += Treads 59 21 3 15 15 "y"
$c += Note 60.5 19.6 "UP" 10 $TEXT
$c += "<rect x='780' y='290' width='320' height='30' fill='none' stroke='$AMBER' stroke-width='2' stroke-dasharray='8 5'/>"
$c += Note 94 27.6 "HIDDEN PASSAGE ?" 12 $AMBER
$c += Note 94 34.5 "TO BE DISCOVERED" 10 $AMBER
foreach ($d in @(@(17,7,"v",3), @(18,36,"v",3), @(65,12,"h",3))) { $c += Door $d[0] $d[1] $d[2] $d[3] }
foreach ($d in @(@(34,10,"h",8), @(34,34,"h",8), @(18,20,"v",6), @(60.5,36,"h",3))) { $c += Door $d[0] $d[1] $d[2] $d[3] "open" }
$c += Mark 78 30.5 "v" 3
$c += Note 39 40.5 "OPEN CELLAR, PACKED DIRT FLOOR" 11
$c += "<text x='175' y='120' text-anchor='middle' transform='rotate(-90 175 120)' font-family='IBM Plex Mono, monospace' font-size='9' fill='$AMBER'>SQUEEZE</text>"
$c += DimH 0 78 (-4)
$c += DimV 0 44 (-6)
Svg (-8) (-7) 120 53 "Cellar plan" $c | Out-File -Encoding utf8 (Join-Path $OutDir "cellar.svg")
"done"
