# Draws the farmhouse floor plans as blueprint-style SVG from the same plan
# numbers (in feet) as scripts/tools/build_house_scenes.gd. Writes one SVG per
# floor into the folder given as the first argument.
#   powershell -File scripts/tools/blueprint_svg.ps1 <out-folder>
param([string]$OutDir = ".")

$S = 10            # pixels per foot
$BG = "#10284a"     # paper
$WALL = "#e3ecfb"   # walls
$THIN = "#8fb2e6"   # stairs, swings, dimensions
$TEXT = "#eef4ff"
$SUB = "#a9c3ea"
$AMBER = "#f2b544"  # cellar door, the hole, hidden passage

function Round-Px($v) { [math]::Round($v, 2) }
function Format-Feet($v) { $ft = [math]::Floor($v); $in = [math]::Round(($v - $ft) * 12); "$ft'-$in&quot;" }

function Room($name, $x, $y, $w, $d, [switch]$NoDims, [double]$Size = 14) {
    $o = "<rect x='$(Round-Px ($x*$S))' y='$(Round-Px ($y*$S))' width='$(Round-Px ($w*$S))' height='$(Round-Px ($d*$S))' fill='none' stroke='$WALL' stroke-width='3'/>"
    if ($name) {
        $cx = Round-Px (($x + $w / 2) * $S); $cy = Round-Px (($y + $d / 2) * $S)
        $o += "<text x='$cx' y='$cy' text-anchor='middle' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='$Size' letter-spacing='1' fill='$TEXT'>$name</text>"
        if (-not $NoDims) {
            $o += "<text x='$cx' y='$(Round-Px ($cy + 16))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='11' fill='$SUB'>$(Format-Feet $w) x $(Format-Feet $d)</text>"
        }
    }
    $o
}

function Door($x, $y, $axis, $w, $kind = "door") {
    $c = if ($kind -eq "accent") { $AMBER } else { $THIN }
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

function Curve($cx, $cy, $ri, $ro, $from, $to, $n) {
    function P($r, $a) { "$(Round-Px (($cx + $r*[math]::Cos($a*[math]::PI/180))*$S)) $(Round-Px (($cy + $r*[math]::Sin($a*[math]::PI/180))*$S))" }
    $sw = if ($to -gt $from) { 1 } else { 0 }
    $o = "<path d='M$(P $ro $from) A$(Round-Px ($ro*$S)) $(Round-Px ($ro*$S)) 0 0 $sw $(P $ro $to) L$(P $ri $to) A$(Round-Px ($ri*$S)) $(Round-Px ($ri*$S)) 0 0 $(1-$sw) $(P $ri $from) Z' fill='none' stroke='$THIN' stroke-width='1.2'/>"
    for ($i = 1; $i -lt $n; $i++) { $a = $from + ($to - $from) * $i / $n; $o += "<path d='M$(P $ri $a) L$(P $ro $a)' stroke='$THIN' stroke-width='0.8'/>" }
    $o
}

function DimH($x1, $x2, $y, $label) {
    $a = Round-Px ($x1*$S); $b = Round-Px ($x2*$S); $yy = Round-Px ($y*$S)
    "<g stroke='$THIN' stroke-width='1'><line x1='$a' y1='$yy' x2='$b' y2='$yy'/><line x1='$a' y1='$(Round-Px ($yy-6))' x2='$a' y2='$(Round-Px ($yy+6))'/><line x1='$b' y1='$(Round-Px ($yy-6))' x2='$b' y2='$(Round-Px ($yy+6))'/></g><text x='$(Round-Px (($a+$b)/2))' y='$(Round-Px ($yy-6))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='12' fill='$TEXT'>$label</text>"
}

function DimV($y1, $y2, $x, $label) {
    $a = Round-Px ($y1*$S); $b = Round-Px ($y2*$S); $xx = Round-Px ($x*$S); $m = Round-Px (($a+$b)/2)
    "<g stroke='$THIN' stroke-width='1'><line x1='$xx' y1='$a' x2='$xx' y2='$b'/><line x1='$(Round-Px ($xx-6))' y1='$a' x2='$(Round-Px ($xx+6))' y2='$a'/><line x1='$(Round-Px ($xx-6))' y1='$b' x2='$(Round-Px ($xx+6))' y2='$b'/></g><text x='$(Round-Px ($xx-8))' y='$m' text-anchor='middle' transform='rotate(-90 $(Round-Px ($xx-8)) $m)' font-family='IBM Plex Mono, monospace' font-size='12' fill='$TEXT'>$label</text>"
}

function Note($x, $y, $text, [double]$Size = 11, $color = $SUB) {
    "<text x='$(Round-Px ($x*$S))' y='$(Round-Px ($y*$S))' text-anchor='middle' font-family='IBM Plex Mono, monospace' font-size='$Size' fill='$color'>$text</text>"
}

function Svg($minx, $miny, $w, $d, $label, $body) {
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='$(Round-Px ($minx*$S)) $(Round-Px ($miny*$S)) $(Round-Px ($w*$S)) $(Round-Px ($d*$S))' width='$(Round-Px ($w*$S))' height='$(Round-Px ($d*$S))' role='img' aria-label='$label'>$body</svg>"
}

# --- Main floor --------------------------------------------------------------
$g = ""
$g += "<rect x='-100' y='100' width='980' height='440' fill='none' stroke='$THIN' stroke-width='1.2' stroke-dasharray='8 5'/>"
$g += "<rect x='-100' y='100' width='100' height='340' fill='$BG'/><rect x='780' y='100' width='100' height='340' fill='$BG'/>"
$g += "<path d='M-100 100 V540 H880 V100' fill='none' stroke='$THIN' stroke-width='1.2' stroke-dasharray='8 5'/>"
$g += "<rect x='0' y='0' width='780' height='440' fill='$BG' stroke='none'/>"
$g += Room "STUDY" 0 0 14 16
$g += Room "POWDER" 14 0 8 8 -NoDims -Size 12
$g += Room "COATS" 14 8 8 8 -NoDims -Size 12
$g += Room "" 22 0 10 16
$g += "<text x='270' y='80' text-anchor='middle' transform='rotate(-90 270 80)' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='14' letter-spacing='1' fill='$TEXT'>BACK HALL</text>"
$g += Room "DINING ROOM" 32 0 20 16
$g += Room "KITCHEN" 52 0 26 16
$g += Room "GREAT ROOM" 0 16 30 28 -Size 18
$g += Room "ENTRANCE HALL" 30 16 24 28 -Size 16
$g += Room "" 54 16 8 28
$g += "<text x='565' y='330' text-anchor='middle' transform='rotate(-90 565 330)' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='14' letter-spacing='1' fill='$TEXT'>REAR HALL</text>"
$g += Room "PANTRY" 62 16 10 8 -Size 12
$g += Room "BROOM" 72 16 6 8 -NoDims -Size 11
$g += Room "LAUNDRY" 62 24 16 8 -Size 12
$g += Room "MUDROOM" 62 32 16 12
$g += Treads 59 21 3 15 15 "y"
$g += Treads 30 16 4 14 22 "y"
$g += Treads 50 16 4 14 22 "y"
$g += Note 32 31.6 "UP" 11 $TEXT
$g += Note 52 31.6 "UP" 11 $TEXT
$g += Note 42 23 "STAIRS UP BOTH SIDES" 10
$g += Note 60.5 37.5 "DN" 10 $TEXT
foreach ($d in @(
    @(42,44,"h",6), @(32,8,"v",3), @(27,0,"h",3), @(27,16,"h",3), @(22,4,"v",3), @(22,12,"v",3), @(7,16,"h",3),
    @(67,16,"h",3), @(75,16,"h",2.5), @(54,37,"v",4), @(62,40,"v",3), @(70,32,"h",3), @(78,38,"v",3))) {
    $g += Door $d[0] $d[1] $d[2] $d[3]
}
foreach ($d in @(@(30,37,"v",12), @(42,16,"h",12), @(52,8,"v",12), @(56.5,16,"h",5))) { $g += Door $d[0] $d[1] $d[2] $d[3] "open" }
$g += Mark 60.5 20 "h" 3
$g += Note 39 51 "WRAPAROUND PORCH" 12 $SUB
$g += DimH 0 78 (-4) "78'-0&quot;"
$g += DimV 0 44 (-14) "44'-0&quot;"
$g += DimH (-10) 88 57 "98'-0&quot; WITH PORCH"
Svg (-16) (-7) 106 66 "Main floor plan" $g | Out-File -Encoding utf8 (Join-Path $OutDir "main.svg")

# --- Upper floor -------------------------------------------------------------
$u = "<rect x='0' y='0' width='780' height='440' fill='$BG'/>"
$u += Room "CHILD'S ROOM" 0 0 10 14 -Size 12
$u += Room "YOUR ROOM" 10 0 14 14
$u += Room "" 6 0 4 5
$u += Room "" 10 0 4 5
$u += Room "LEFT HALL" 0 14 24 8 -NoDims
$u += Room "BEDROOM 1" 0 22 24 22
$u += Room "BATH" 16 22 8 10 -NoDims -Size 12
$u += Room "BEDROOM 3" 60 0 18 14
$u += Room "RIGHT HALL" 60 14 18 8 -NoDims
$u += Room "BEDROOM 4" 60 22 18 22
$u += Room "BATH" 60 22 8 10 -NoDims -Size 12
$u += "<path d='M240 0 H600 M240 440 H600' stroke='$WALL' stroke-width='3'/>"
$u += "<path d='M340 160 H500 M300 160 V440 M540 160 V440' stroke='$WALL' stroke-width='5'/>"
$u += "<rect x='300' y='160' width='240' height='280' fill='none' stroke='$THIN' stroke-width='1' stroke-dasharray='6 5'/>"
$u += Treads 30 16 4 14 22 "y"
$u += Treads 50 16 4 14 22 "y"
$u += Note 42 7 "UPPER LANDING" 14 $TEXT
$u += Note 42 8.8 "36'-0&quot; x 16'-0&quot;" 11
$u += "<rect x='400' y='10' width='40' height='30' fill='none' stroke='$THIN' stroke-width='1' stroke-dasharray='4 3'/>"
$u += Note 42 2.5 "ATTIC" 9
$u += Note 42 33 "OPEN TO" 12
$u += Note 42 34.6 "ENTRANCE HALL BELOW" 12
$u += "<text x='270' y='300' text-anchor='middle' transform='rotate(-90 270 300)' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='13' letter-spacing='1' fill='$TEXT'>GALLERY</text>"
$u += "<text x='570' y='300' text-anchor='middle' transform='rotate(-90 570 300)' font-family='Barlow Condensed, sans-serif' font-weight='600' font-size='13' letter-spacing='1' fill='$TEXT'>GALLERY</text>"
foreach ($d in @(@(24,7,"v",3), @(5,14,"h",3), @(12,22,"h",3), @(16,27,"v",3), @(60,7,"v",3), @(69,22,"h",3), @(68,27,"v",3), @(12,5,"h",2.5), @(8,5,"h",2.5))) {
    $u += Door $d[0] $d[1] $d[2] $d[3]
}
foreach ($d in @(@(24,18,"v",6), @(60,18,"v",6))) { $u += Door $d[0] $d[1] $d[2] $d[3] "open" }
$u += Mark 10 2.5 "v" 1.3
$u += DimH 0 78 (-4) "78'-0&quot;"
$u += DimV 0 44 (-6) "44'-0&quot;"
Svg (-8) (-7) 90 53 "Upper floor plan" $u | Out-File -Encoding utf8 (Join-Path $OutDir "upper.svg")

# --- Cellar ------------------------------------------------------------------
$c = "<rect x='0' y='0' width='780' height='440' fill='$BG'/>"
$c += Room "" 0 0 78 44
$c += Room "STORAGE" 0 0 16.4 14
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
foreach ($d in @(@(16.4,7,"v",3), @(18,36,"v",3), @(65,12,"h",3))) { $c += Door $d[0] $d[1] $d[2] $d[3] }
foreach ($d in @(@(34,10,"h",8), @(34,34,"h",8), @(18,20,"v",6), @(60.5,36,"h",3))) { $c += Door $d[0] $d[1] $d[2] $d[3] "open" }
$c += Mark 78 30.5 "v" 3
$c += Note 39 40.5 "OPEN CELLAR, PACKED DIRT FLOOR" 11
$c += "<text x='172' y='120' text-anchor='middle' transform='rotate(-90 172 120)' font-family='IBM Plex Mono, monospace' font-size='9' fill='$AMBER'>SQUEEZE</text>"
$c += DimH 0 78 (-4) "78'-0&quot;"
$c += DimV 0 44 (-6) "44'-0&quot;"
Svg (-8) (-7) 120 53 "Cellar plan" $c | Out-File -Encoding utf8 (Join-Path $OutDir "cellar.svg")
"done"
