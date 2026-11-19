# The decorations of the cave biomes (CaveBiomeConfig): one cave() per type
# of CaveDecorConfig, one model per height it grows to. Coordinates are
# cell-centred as in designs.pl (see CaveKit): dx, dz from -7.5 to 7.5 for a
# one-cell piece and -23.5 to 23.5 for a big one (footprint 1: art over the
# 3 x 3 cells round its stem), y from 0 up, $TOP the highest row.
#
# A big piece stands on ONE cell, and the floor of the cells round it may be
# a block higher or lower than its own. So whatever reaches the floor stays
# within about a cell of the middle, and the wide part (a cap, a leaf, a
# crystal leaning out) starts higher up.
#
# Every set is built to read as its place: Lush Hollow soft and green with
# warm berry light, the Glowshroom Grotto blue and lit by its own gills, the
# Glacial Rift clear old ice, the Magma Depths black rock with molten
# seams, the Prismatic Geode a jewel box, the Starfall Hollow a night sky.
package CaveBiomeArt;
use strict; use warnings;
use POSIX qw(floor ceil);
use List::Util qw(min max);
use VoxLib;
use DecorKit;
use CaveKit;

my $PI = 3.14159265358979;

# ---------------------------------------------------------------- helpers

sub hyp { return sqrt($_[0] * $_[0] + $_[1] * $_[1]) }
sub clamp { my ($v, $a, $b) = @_; return $v < $a ? $a : $v > $b ? $b : $v }
sub lerp { return $_[0] + ($_[1] - $_[0]) * $_[2] }
sub smooth { my $t = clamp($_[0], 0, 1); return $t * $t * (3 - 2 * $t) }
sub dot3 { return $_[0][0] * $_[1][0] + $_[0][1] * $_[1][1] + $_[0][2] * $_[1][2] }
sub cross3 { my ($a, $b) = @_; return [ $a->[1] * $b->[2] - $a->[2] * $b->[1], $a->[2] * $b->[0] - $a->[0] * $b->[2], $a->[0] * $b->[1] - $a->[1] * $b->[0] ] }
sub unit3 { my $v = shift; my $l = sqrt(dot3($v, $v)) || 1; return [ map { $_ / $l } @$v ] }

# The eight images of (a, b) under the mirrors of the square, without repeats.
sub d4 {
	my ($a, $b) = @_;
	my %seen;
	return grep { !$seen{"$_->[0],$_->[1]"}++ }
		map { ([ $_->[0], $_->[1] ], [ $_->[1], $_->[0] ]) }
		([ $a, $b ], [ -$a, $b ], [ $a, -$b ], [ -$a, -$b ]);
}

# One voxel at a cell-centred point (any real coordinates).
# Points past the edge of the piece's cells are dropped: thin things (a leaf
# tip) may brush the edge.
sub vox {
	my ($x, $y, $z) = (floor($_[0]), floor($_[1] + 0.5), floor($_[2]));
	my $H = $CaveKit::HALF;
	return if $x < -$H || $x >= $H || $z < -$H || $z >= $H;
	VoxLib::setv($x, $y, $z, $_[3]);
}

# Every voxel whose centre lies in the box, coloured by f(dx, y, dz); f
# returns a colour (or picker) or undef to leave the voxel alone.
sub fill {
	my ($x0, $x1, $y0, $y1, $z0, $z1, $f) = @_;
	my $H = $CaveKit::HALF;
	my ($xa, $xb) = (max(-$H, ceil($x0 - 0.5 - 1e-9)), min($H - 1, floor($x1 - 0.5 + 1e-9)));
	my ($za, $zb) = (max(-$H, ceil($z0 - 0.5 - 1e-9)), min($H - 1, floor($z1 - 0.5 + 1e-9)));
	for my $y (max(0, ceil($y0 - 1e-9)) .. floor($y1 + 1e-9)) {
		for my $x ($xa .. $xb) {
			for my $z ($za .. $zb) {
				my $c = $f->($x + 0.5, $y, $z + 0.5);
				VoxLib::setv($x, $y, $z, $c) if defined $c;
			}
		}
	}
}

# Cross-sections in a crystal's own frame (u across, v the other way).
sub shape_metric {
	my ($shape, $u, $v) = @_;
	my ($a, $b) = (abs $u, abs $v);
	return sqrt($a * $a + $b * $b) if $shape eq 'round';
	return $a > $b ? $a : $b if $shape eq 'square';
	return $a + $b if $shape eq 'diamond';
	if ($shape eq 'oct') { my $m = $a > $b ? $a : $b; my $c = ($a + $b) / 1.3; return $m > $c ? $m : $c }
	# A hexagon with corners on the u axis (circumradius units).
	if ($shape eq 'hex') { my $p = $b / 0.8660254; my $q = $a + $b * 0.5773503; return $p > $q ? $p : $q }
	# A four-pointed star, points on the u and v axes.
	if ($shape eq 'star') {
		my $r = sqrt($a * $a + $b * $b);
		return 0 if $r < 1e-9;
		my $c = abs(($a * $a - $b * $b) / ($r * $r));
		return $r / (0.38 + 0.62 * $c**2.2);
	}
	die "unknown shape $shape\n";
}

# A crystal (or any tapered prism) from `base` along `dir`: a prism of radius
# r (r1 at the shoulder) for `len`, then a point over `tip`. Drawn `sink`
# behind the base too, into whatever it grows from. c->(t, q, u, v) colours
# it: t from 0 at the base to 1 at the point, q from 0 on the axis to 1 at
# the surface.
sub xtal {
	my (%o) = @_;
	my $b = $o{base};
	my $d = unit3($o{dir} // [ 0, 1, 0 ]);
	my ($len, $tip, $r) = @o{qw(len tip r)};
	my $r1 = $o{r1} // $r;
	my $shape = $o{shape} // 'oct';
	my $sink = $o{sink} // 3;
	my $e1 = abs($d->[1]) > 0.9999 ? [ 1, 0, 0 ] : unit3([ -$d->[2], 0, $d->[0] ]);
	my $e2 = cross3($d, $e1);
	if ($o{spin}) {
		my ($c, $s) = (cos($o{spin}), sin($o{spin}));
		($e1, $e2) = ([ map { $c * $e1->[$_] + $s * $e2->[$_] } 0 .. 2 ], [ map { -$s * $e1->[$_] + $c * $e2->[$_] } 0 .. 2 ]);
	}
	my $end = $len + $tip;
	my @a = map { $b->[$_] - $d->[$_] * $sink } 0 .. 2;
	my @z = map { $b->[$_] + $d->[$_] * $end } 0 .. 2;
	my $pad = 1.6 * max($r, $r1) + 1;
	fill(min($a[0], $z[0]) - $pad, max($a[0], $z[0]) + $pad, min($a[1], $z[1]) - $pad, max($a[1], $z[1]) + $pad,
		min($a[2], $z[2]) - $pad, max($a[2], $z[2]) + $pad, sub {
		my ($x, $y, $z) = @_;
		my $p = [ $x - $b->[0], $y - $b->[1], $z - $b->[2] ];
		my $t = dot3($p, $d);
		return undef if $t < -$sink || $t > $end + 0.3;
		my $rr = $t <= $len ? $r + ($r1 - $r) * max(0, $t) / $len : $r1 * ($end - $t) / $tip;
		$rr = 0.5 if $rr < 0.5;
		my ($u, $v) = (dot3($p, $e1), dot3($p, $e2));
		my $m = shape_metric($shape, $u, $v);
		return undef if $m > $rr + 1e-6;
		return $o{c}->($t / $end, $m / $rr, $u, $v, $x, $y, $z);
	});
}

# Colours stepping through hex stops: ramp(name, steps, stops...) ->
# sub(t, x, y, z) giving the colour at t (0..1), dithered between
# neighbouring steps when a position is passed.
sub ramp {
	my ($name, $steps, @stops) = @_;
	my $glow = $name =~ /^neon/;
	my @names;
	for my $i (0 .. $steps - 1) {
		my $s = $steps == 1 ? 0 : $i / ($steps - 1) * $#stops;
		my $k = min(floor($s), $#stops - 1);
		$k = 0 if $k < 0;
		my $f = $#stops ? $s - $k : 0;
		my $a = DecorKit::hex2rgb($stops[$k]);
		my $c = DecorKit::hex2rgb($stops[ $#stops ? $k + 1 : 0 ]);
		my @rgb = map { int(lerp($a->[$_], $c->[$_], $f) + 0.5) } 0 .. 2;
		push @names, $glow ? glow("$name$i", @rgb) : solid("$name$i", @rgb);
	}
	return sub {
		my ($t, $x, $y, $z) = @_;
		my $s = clamp($t, 0, 1) * ($steps - 1);
		my $k = floor($s);
		$k++ if defined $x && $k < $steps - 1 && VoxLib::noise(floor($x), $y, floor($z), length $name) < $s - $k;
		return $names[ clamp($k, 0, $steps - 1) ];
	};
}

# A point on a Catmull-Rom curve through pts at s (0..1).
sub curve {
	my ($pts, $s) = @_;
	my $n = $#$pts;
	my $f = clamp($s, 0, 1) * $n;
	my $i = min(floor($f), $n - 1);
	my $t = $f - $i;
	my @p = map { $pts->[ clamp($_, 0, $n) ] } ($i - 1, $i, $i + 1, $i + 2);
	return map {
		my $k = $_;
		0.5 * (2 * $p[1][$k] + (-$p[0][$k] + $p[2][$k]) * $t + (2 * $p[0][$k] - 5 * $p[1][$k] + 4 * $p[2][$k] - $p[3][$k]) * $t * $t
			+ (-$p[0][$k] + 3 * $p[1][$k] - 3 * $p[2][$k] + $p[3][$k]) * $t * $t * $t);
	} 0 .. 2;
}

# A tube along a curve: radius r->(s), one colour (or picker).
sub tube {
	my ($pts, $r, $c, $steps) = @_;
	$steps //= 24;
	my @q = map { [ curve($pts, $_ / $steps) ] } 0 .. $steps;
	for my $i (0 .. $steps - 1) {
		cap(P(@{ $q[$i] }), P(@{ $q[ $i + 1 ] }), $r->($i / $steps), $r->(($i + 1) / $steps), $c);
	}
}

# A flat blade (a leaf, a frond) along a curve: half-width w->(s) across the
# horizontal `side`, the edges falling by droop->(s) * f^2, coloured c->(s, f).
sub blade {
	my (%o) = @_;
	my $steps = $o{steps} // 48;
	my $side = $o{side};
	for my $i (0 .. $steps) {
		my $s = $i / $steps;
		my @p = curve($o{pts}, $s);
		my $w = $o{w}->($s);
		my $droop = $o{droop} ? $o{droop}->($s) : 0;
		for (my $k = -$w; $k <= $w + 1e-9; $k += 0.3) {
			my $f = $w > 0 ? abs($k) / $w : 0;
			vox($p[0] + $side->[0] * $k, $p[1] - $droop * $f * $f, $p[2] + $side->[2] * $k, $o{c}->($s, $f));
		}
	}
}

# Every piece in this file drops specks of under four voxels (see CaveKit
# prune) unless it says otherwise.
sub art { my ($block, %o) = @_; return cave($block, prune => 4, %o) }

sub setvox {
	my ($x, $y, $z, $c) = @_;
	my $H = $CaveKit::HALF;
	return if $x < -$H || $x >= $H || $z < -$H || $z >= $H;
	VoxLib::setv($x, $y, $z, $c);
}

# A one-voxel line through the points, joined face to face: where it steps
# across x and z at once both corner voxels are set (so a line on a mirror
# diagonal stays symmetric), and it moves across before it moves down.
sub path6 {
	my ($pts, $c) = @_;
	my $prev;
	for my $p (@$pts) {
		my @v = (floor($p->[0]), floor($p->[1] + 0.5), floor($p->[2]));
		if (!$prev) { setvox(@v, $c); $prev = \@v; next }
		my @a = @$prev;
		while ($a[0] != $v[0] || $a[1] != $v[1] || $a[2] != $v[2]) {
			my ($sx, $sz) = ($v[0] <=> $a[0], $v[2] <=> $a[2]);
			my @n;
			if ($sx && $sz) {
				setvox($a[0] + $sx, $a[1], $a[2], $c);
				setvox($a[0], $a[1], $a[2] + $sz, $c);
				@n = ($a[0] + $sx, $a[1], $a[2] + $sz);
			} elsif ($sx || $sz) {
				@n = ($a[0] + $sx, $a[1], $a[2] + $sz);
			} else {
				@n = ($a[0], $a[1] + ($v[1] <=> $a[1]), $a[2]);
			}
			setvox(@n, $c);
			@a = @n;
		}
		$prev = \@v;
	}
}

# path6 along a curve, densely sampled.
sub curve6 {
	my ($pts, $c, $steps) = @_;
	$steps //= 40;
	path6([ map { [ curve($pts, $_ / $steps) ] } 0 .. $steps ], $c);
}

# ---------------------------------------------------------------- palettes

# Lush Hollow
DecorKit::retex(dripleaf      => 'grass_top', '5a9c3a', '6aae46', '4e8c32');
DecorKit::retex(dripleaf_pale => 'grass_top', '8cbe62', '9ccc70', '80b058');
DecorKit::retex(azalea        => 'grass_top', '3f6f2a', '4c7f30', '355f24');
DecorKit::retex(azalea_light  => 'grass_top', '5c8f38', '6aa040', '527f32');
DecorKit::retex(lush_moss     => 'grass_top', '4f7f30', '5e9238', '446f2a');
DecorKit::retex(lush_bark     => 'dirt',      '6a4a2c', '5a3c22', '7a5634');

# Glowshroom Grotto
DecorKit::retex(gshroom_cap   => 'snow',  '2a50b4', '3160c6');
DecorKit::retex(gshroom_rim   => 'snow',  '213f94', '2848a6');
DecorKit::retex(gshroom_stem  => 'stone', 'b2c8ee', 'c4d8f6');
DecorKit::retex(gshroom_root  => 'stone', '8aa0c4', '9ab0d2');
DecorKit::retex(mycelium      => 'grass_top', '3c5ca8', '4a6cb8', '34508f');
DecorKit::retex(mycelium_web  => 'snow',  '7e98d8', '90a8e2');

# ======================================================== Lush Hollow
# Soft and green: a canopy of big dripleaves over ferns and flowering
# azalea, vines of glow berries hanging warm orange from the roots above.

art('BigDripleaf', biome => 'LushHollow', anchor => 'floor', footprint => 1, talls => [ 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my $R = 22.8;
	my $yc = $TOP;
	# The leaf: flat across the middle, its rim rolling down in sixteen soft
	# scallops, veins branching from the middle toward the edge.
	my $lh = sub { my $q = shift; return $yc - 0.6 * smooth(($q - 0.45) / 0.4) - 1.8 * smooth(($q - 0.84) / 0.16)**1.4 };
	my $outline = sub { my $th = shift; return $R * (0.94 + 0.06 * abs(cos(8 * $th))) };
	my $top = tex('dripleaf');
	my $rimc = tex('dripleaf', 0.86);
	my $under = tex('dripleaf_pale');
	my $vein = solid(vein => 0xa4, 0xcc, 0x6c);
	my $vein_under = solid(vein_under => 0xb0, 0xd4, 0x80);
	my $margin = solid(margin => 0x3a, 0x6c, 0x26);

	# Distance to the vein network: a main vein out along each axis and
	# diagonal, three pairs of side veins off each, angled to the rim.
	my @branch = ([ 4.5, 8.0 ], [ 9.0, 7.0 ], [ 13.5, 5.5 ]);
	my ($bc, $bs) = (cos(0.68), sin(0.68));
	my $veinAt = sub {
		my ($x, $z) = @_;
		my $d = hyp($x, $z);
		my $th = atan2($z, $x);
		my $k0 = floor($th / ($PI / 4) + 0.5);
		my ($best, $main) = (99, 0);
		for my $k ($k0 - 1 .. $k0 + 1) {
			my $a = $th - $k * $PI / 4;
			my ($al, $ac) = ($d * cos($a), abs($d * sin($a)));
			next if $al < -2;
			if ($al > 1.5 && $ac < $best) { ($best, $main) = ($ac, 1) }
			for my $b (@branch) {
				my ($s0, $len) = @$b;
				my ($px, $py) = ($al - $s0, $ac);
				my $t = clamp($px * $bc + $py * $bs, 0, $len);
				my $e = hyp($px - $t * $bc, $py - $t * $bs);
				($best, $main) = ($e, 0) if $e < $best;
			}
		}
		return ($best, $main);
	};

	fill(-$R - 1, $R + 1, $yc - 5, $TOP, -$R - 1, $R + 1, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $q = $d / $outline->(atan2($z, $x));
		return undef if $q > 1;
		my $h = floor($lh->($q) + 0.5);
		return undef if $y > $h || $y < $h - 2;
		my ($dv, $main) = $veinAt->($x, $z);
		if ($y == $h) {
			return $margin if $q > 0.96;
			return $vein if $d > 1.8 && $q < 0.92 && $dv < ($main ? 0.6 : 0.42);
			return $q > 0.86 ? $rimc : $top;
		}
		if ($y == $h - 1) {
			return $margin if $q > 0.96;
			return $vein_under if $main && $d > 2 && $q < 0.9 && $dv < 0.6;
			return $under;
		}
		# Ribs under the main veins: the leaf's structure, seen from below.
		return $vein_under if $main && $d > 3 && $q < 0.72 && $dv < 0.6;
		return undef;
	});

	# The stalk: slender, darker toward the foot, flaring into the leaf.
	my $stalk = pal(stalk => '4c8c36', '56983c', '427e2e');
	my $stalk_dark = pal(stalk_dark => '3c6e2a', '447a2e', '356226');
	fill(-6, 6, 0, $yc, -6, 6, sub {
		my ($x, $y, $z) = @_;
		my $r = 1.5 + 0.5 * (1 - $y / $yc)**2 + 2.0 * smooth(($y - ($yc - 5)) / 5)**2;
		return undef if hyp($x, $z) > $r;
		return $y < 8 ? $stalk_dark : $stalk;
	});

	# Young leaves round the foot: small round leaves on short stalks, on
	# the diagonals and (smaller still) on the axes.
	my $young = tex('dripleaf', 1.06);
	my $young_under = tex('dripleaf_pale');
	for my $set ([ [ orbit_diag(1) ], 5.4, 7, 2.7 ], [ [ orbit_axis(1) ], 4.4, 4, 1.9 ]) {
		my ($dirs, $reach, $ly, $lr) = @$set;
		for my $dir (@$dirs) {
			my ($ux, $uz) = map { $_ / hyp(@$dir) } @$dir;
			my ($cx, $cz) = ($reach * $ux, $reach * $uz);
			curve6([ [ 0.9 * $ux, 0, 0.9 * $uz ], [ 1.6 * $ux, $ly * 0.5, 1.6 * $uz ], [ 0.75 * $cx, $ly - 0.8, 0.75 * $cz ], [ $cx, $ly - 1, $cz ] ],
				$stalk, 10);
			fill($cx - $lr - 1, $cx + $lr + 1, $ly - 2, $ly, $cz - $lr - 1, $cz + $lr + 1, sub {
				my ($x, $y, $z) = @_;
				my $q = hyp($x - $cx, $z - $cz) / $lr;
				return undef if $q > 1;
				my $h = $ly - ($q > 0.72 ? 1 : 0);
				return $y == $h ? ($q > 0.9 ? $margin : $young) : $y == $h - 1 ? $young_under : undef;
			});
		}
	}
	dome(cy => -0.5, r => 3.4, ry => 2.2, c => tex('lush_moss'));
});

art('GlowBerryVine', biome => 'LushHollow', anchor => 'ceiling', talls => [ 1, 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my $vine = pal(vine => '4a7a2e', '558a34', '3f6a28');
	my $leaf = solid(leaf => 0x5c, 0x94, 0x38);
	my $leaf_light = solid(leaf_light => 0x7c, 0xb0, 0x4a);
	my $berry = solid(berry => 0xd2, 0x74, 0x1e);
	my $berry_glow = glow(berry_glow => 0xe0, 0x66, 0x10);

	# Moss on the ceiling it hangs from.
	field($TOP, $TOP, sub { my $d = hyp($_[0], $_[2]); $d <= 5.4 + 1.6 * snoise($_[0], 0, $_[2], 5) }, tex('lush_moss'));
	cone(y0 => $TOP, y1 => $TOP - 2, r0 => 3.6, r1 => 2.0, c => tex('lush_moss'));

	# A berry: 2 x 2 x 2 voxels round a voxel corner, glowing underneath.
	my $berryAt = sub {
		my ($bx, $by, $bz, $rows) = @_;
		for my $ox (-0.5, 0.5) {
			for my $oz (-0.5, 0.5) {
				vox($bx + $ox, $by - $_, $bz + $oz, $_ == $rows - 1 ? $berry_glow : $berry) for 0 .. $rows - 1;
			}
		}
	};
	# A leaf: a short blade rising out from (px, py, pz) along (ux, uz).
	my $leafAt = sub {
		my ($px, $py, $pz, $ux, $uz, $len) = @_;
		my @pts = map { [ $px + $ux * $_, $py + int(($_ + 1) / 2), $pz + $uz * $_ ] } 0 .. $len;
		path6(\@pts, $leaf);
		vox(@{ $pts[-1] }, $leaf_light);
		# Leaves are broad in the middle: a second row under it.
		vox($_->[0], $_->[1] - 1, $_->[2], $leaf) for @pts[ 2 .. $len - 1 ];
	};

	# The main vine down the middle, two voxels thick; leaves out on the
	# diagonals and the axes in turn, berries between them, a bunch at the end.
	my $end = 2;
	field($end, $TOP - 1, sub { abs($_[0]) < 1 && abs($_[2]) < 1 }, $vine);
	my $node = 0;
	for (my $y = $TOP - 3; $y > $end + 2; $y -= 4, $node++) {
		if ($node % 2) {
			for my $p (orbit_diag(1)) { $leafAt->(0.5 * $p->[0], $y, 0.5 * $p->[1], $p->[0], $p->[1], 3) }
		} else {
			for my $p (orbit_axis(1)) {
				for my $o (-0.5, 0.5) {
					$leafAt->($p->[0] * 0.5 + ($p->[0] ? 0 : $o), $y, $p->[1] * 0.5 + ($p->[1] ? 0 : $o), $p->[0], $p->[1], 2);
				}
			}
			$berryAt->(2 * $_->[0], $y - 2, 2 * $_->[1], 2) for orbit_axis(1);
		}
	}
	$berryAt->(0, $end, 0, 3);
	$berryAt->(2 * $_->[0], $end + 2, 2 * $_->[1], 2) for orbit_axis(1);

	# Four more on the diagonals, one voxel thick, swaying out and back,
	# with leaves in opposite pairs and berries hanging off the outside.
	my $dend = $TOP - int(0.55 * $H);
	for my $dir (orbit_diag(1)) {
		my ($ux, $uz) = map { $_ / sqrt(2) } @$dir;
		my @pts;
		for my $i (0 .. 8) {
			my $k = $i / 8;
			my $r = 1.9 + 4.4 * $k**0.75;
			push @pts, [ $r * $ux, $TOP - $k * ($TOP - $dend), $r * $uz ];
		}
		curve6(\@pts, $vine, 4 * ($TOP - $dend));
		my $n = 0;
		for (my $y = $TOP - 5; $y > $dend + 1; $y -= 4, $n++) {
			my ($px, undef, $pz) = curve(\@pts, ($TOP - $y) / ($TOP - $dend));
			if ($n % 2 == 0) {
				$leafAt->($px, $y, $pz, $_ * -$uz, $_ * $ux, 3) for (1, -1);
			} else {
				$leafAt->($px, $y, $pz, $ux, $uz, 2);
				my $c = floor(hyp($px, $pz) / sqrt(2) + 0.5);
				$berryAt->($c * $dir->[0], $y - 2, $c * $dir->[1], 2);
			}
		}
		my ($ex, undef, $ez) = curve(\@pts, 1);
		my $c = floor(hyp($ex, $ez) / sqrt(2) + 0.5);
		$berryAt->($c * $dir->[0], $dend, $c * $dir->[1], 2);
	}
});

art('AzaleaBush', biome => 'LushHollow', anchor => 'floor', talls => [1], body => sub {
	my $leaf = tex('azalea');
	my $leaf_light = tex('azalea_light');
	my $bark = tex('lush_bark');
	# A short, gnarled trunk with roots out on the diagonals.
	cone(y0 => 0, y1 => 6, r0 => 2.0, r1 => 1.4, c => $bark);
	for my $p (orbit_diag(1)) {
		cap(P(0.8 * $p->[0], 2, 0.8 * $p->[1]), P(3.6 * $p->[0], 0, 3.6 * $p->[1]), 0.9, 0.6, $bark);
	}
	# The crown: overlapping clumps, ragged at the surface, lighter on top.
	my @blobs = ([ 0, 0, 9.6, 5.6, 4.6 ]);
	push @blobs, map { [ @$_, 8.4, 3.6, 3.2 ] } map { [ $_->[0] * 4.0, $_->[1] * 4.0 ] } orbit_axis(1);
	push @blobs, map { [ @$_, 10.8, 3.3, 3.0 ] } map { [ $_->[0] * 3.3, $_->[1] * 3.3 ] } orbit_diag(1);
	push @blobs, map { [ @$_, 6.4, 2.6, 2.2 ] } map { [ $_->[0] * 4.6, $_->[1] * 4.6 ] } orbit_diag(1);
	my $inside = sub {
		my ($x, $y, $z, $grow) = @_;
		for my $b (@blobs) {
			my ($bx, $bz, $by, $r, $ry) = @$b;
			my ($dx, $dy, $dz) = (($x - $bx) / ($r + $grow), ($y - $by) / ($ry + $grow), ($z - $bz) / ($r + $grow));
			return 1 if $dx * $dx + $dy * $dy + $dz * $dz <= 1;
		}
		return 0;
	};
	fill(-7.5, 7.5, 3, 15, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		return undef unless $inside->($x, $y, $z, 0);
		# Bite leafy notches out of the surface.
		return undef if !$inside->($x, $y, $z, -0.9) && snoise($x, $y, $z, 9) < 0.2;
		return $y >= 11 ? $leaf_light : $leaf;
	});
	# Pink blossoms: four petals round a pale 2 x 2 heart (even-sized, so a
	# blossom centred on a mirror line stays symmetric), set into the crown.
	my $petal = pal(petal => 'e07ab4', 'd06aa6', 'ea8cc2');
	my $heart = solid(heart => 0xf6, 0xd8, 0x7a);
	my $flower = sub {
		my ($fx, $fy, $fz, $axis) = @_;
		for my $a (-1.5, -0.5, 0.5, 1.5) {
			for my $b (-1.5, -0.5, 0.5, 1.5) {
				next if abs($a) > 1 && abs($b) > 1;
				my $c = abs($a) < 1 && abs($b) < 1 ? $heart : $petal;
				if ($axis eq 'y') { vox($fx + $a, $fy, $fz + $b, $c) }
				elsif ($axis eq 'x') { vox($fx, $fy + $a, $fz + $b, $c) }
				else { vox($fx + $a, $fy + $b, $fz, $c) }
			}
		}
	};
	$flower->(0, 14.6, 0, 'y');
	for my $p (orbit_diag(3.8)) { $flower->($p->[0], 13.6, $p->[1], 'y') }
	for my $p (orbit_axis(7.2)) { $flower->($p->[0], 8, $p->[1], $p->[0] ? 'x' : 'z') }
});

art('LushFern', biome => 'LushHollow', anchor => 'floor', talls => [1], body => sub {
	my $rachis = solid(rachis => 0x46, 0x74, 0x2a);
	my $pinna = ramp(fern => 6, '3c7428', '559436', '76b448', '9ccc60');
	my $curl = solid(curl => 0x84, 0xba, 0x56);
	# A frond: a rachis along pts with leaflets (pinnae) every few steps, gaps
	# between them, angled toward the tip, longest mid-frond: a comb, not a
	# sheet. Leaflets stop at `bare` (a young frond's curled tip).
	my $frond = sub {
		my ($pts, $sx, $sz, $maxLen, $bare) = @_;
		my $N = 44;
		my @spine = map { [ curve($pts, $_ / $N) ] } 0 .. $N;
		my $cut = int($bare * $N);
		path6([ @spine[ 0 .. $cut ] ], $rachis);
		path6([ @spine[ $cut .. $N ] ], $curl) if $cut < $N;
		for my $i (0 .. $N) {
			my $s = $i / $N;
			my @p = curve($pts, $s);
			next if $s < 0.14 || $s > $bare || $i % 3;
			my $len = $maxLen * sin($PI * min(1, ($s - 0.08) / ($bare - 0.02)))**0.7;
			my @q = curve($pts, min(1, $s + 0.05));
			my ($tx, $ty, $tz) = map { $q[$_] - $p[$_] } 0 .. 2;
			my $tl = sqrt($tx * $tx + $ty * $ty + $tz * $tz) || 1;
			for my $sgn (1, -1) {
				my $at = sub { my $k = shift; [ $p[0] + $sgn * $sx * $k + 0.4 * $k * $tx / $tl, $p[1] - 0.18 * $k + 0.4 * $k * $ty / $tl, $p[2] + $sgn * $sz * $k + 0.4 * $k * $tz / $tl ] };
				path6([ map { $at->($_ * $len / 6) } 0 .. 3 ], $pinna->($s * 0.8, $p[0], $p[1], $p[2]));
				path6([ map { $at->($_ * $len / 6) } 3 .. 6 ], $pinna->($s * 0.8 + 0.2, $p[0], $p[1], $p[2]));
			}
		}
	};
	# Four grown fronds on the diagonals, arching out and down.
	for my $dir (orbit_diag(1)) {
		my ($ux, $uz) = map { $_ / sqrt(2) } @$dir;
		my @prof = ([ 0.6, 1 ], [ 1.9, 6 ], [ 3.8, 9.2 ], [ 6.2, 9.8 ], [ 8.3, 7.6 ], [ 9.6, 4.4 ]);
		$frond->([ map { [ $_->[0] * $ux, $_->[1], $_->[0] * $uz ] } @prof ], -$uz, $ux, 2.7, 0.97);
	}
	# Four young ones on the axes, still upright, their tips unrolling.
	for my $dir (orbit_axis(1)) {
		my ($ux, $uz) = @$dir;
		my @prof = ([ 0.5, 1 ], [ 1.0, 6 ], [ 1.6, 10 ], [ 2.5, 12.8 ], [ 3.6, 13.4 ], [ 4.3, 12.4 ], [ 4.0, 11.3 ], [ 3.3, 11.6 ]);
		$frond->([ map { [ $_->[0] * $ux, $_->[1], $_->[0] * $uz ] } @prof ], -$uz, $ux, 1.6, 0.66);
	}
	# The crown, brown where the old fronds died back.
	dome(cy => -0.4, r => 2.6, ry => 2.2, c => tex('lush_bark'));
});

# ================================================== Glowshroom Grotto
# Blue and lit by itself: giant domed caps glowing underneath, slender bell
# caps and little clusters on the mycelium, spore-beaded veils overhead.

# Gills under a cap: thin glowing fins with dark gaps, n round the stem.
# Symmetric under the eight mirrors when n is a multiple of 8.
sub gill { my ($th, $n) = @_; my $a = $th * $n / (2 * $PI); return abs($a - floor($a + 0.5)) < 0.18 }

art('GiantGlowshroom', biome => 'MushroomGrotto', anchor => 'floor', footprint => 1, talls => [ 3, 4 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my $Rc = 22.6;
	my $capH = $t == 3 ? 13 : 15;
	my $yb = $TOP - $capH;
	my $stem = tex('gshroom_stem');
	my $root = tex('gshroom_root');
	my $cap = tex('gshroom_cap');
	my $rim = tex('gshroom_rim');
	my $spot = pal(spot => '7ccaf0', '8ad6f6', '70bce8');
	my $gill = glow(gill => 0x26, 0x7c, 0xe6);
	my $gap = solid(gap => 0x18, 0x2c, 0x6a);
	my $drop = glow(drop => 0x2e, 0x96, 0xee);

	# Stem: a slight swell low down, narrowing up, roots flaring at the foot.
	my $stemTop = $yb + 3;
	my $rs = sub {
		my $y = shift;
		my $f = $y / $stemTop;
		my $r = 4.5 + 0.7 * sin($f * $PI) - 0.6 * $f;
		$r += 2.0 * (1 - $y / 5)**2 if $y < 5;
		return $r;
	};
	fill(-9, 9, 0, $stemTop, -9, 9, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		return undef if $d > $rs->($y);
		return $y < 6 ? $root : $stem;
	});
	for my $p (orbit_diag(1)) {
		cap(P(2.6 * $p->[0], 6, 2.6 * $p->[1]), P(6.0 * $p->[0], 0, 6.0 * $p->[1]), 1.7, 1.0, $root);
	}
	# The ring: a thin skirt hanging off the stem, scalloped at its hem.
	my $ring = solid(ring => 0xd2, 0xe0, 0xf4);
	my $yr = $stemTop - ($t == 3 ? 10 : 13);
	fill(-10, 10, $yr - 4, $yr, -10, 10, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $k = ($yr - $y) / 4;
		my $out = $rs->($y) + 0.5 + 2.8 * sqrt($k);
		return undef if $d > $out + 0.1 || $d < ($y == $yr ? $rs->($y) - 0.5 : $out - 1.0);
		return undef if $y == $yr - 4 && cos(16 * atan2($z, $x)) < -0.2;
		return $ring;
	});

	# Cap: a broad dome, its rim scalloped into eight soft lobes and rolled
	# down; underneath, glowing gills with dark gaps between them.
	my $outline = sub { my $th = shift; return $Rc * (0.955 + 0.045 * abs(cos(4 * $th))) };
	my $upper = sub { my $q = shift; return $yb + $capH * (1 - $q**2.4)**0.55 };
	my $lower = sub { my $q = shift; return $yb + 2.8 * (1 - $q)**1.3 - 2.6 * $q**7 };
	my @spots = ([ 0, 0, 3.4 ]);
	push @spots, map { [ @$_, 2.7 ] } orbit_axis(10.5);
	push @spots, map { [ @$_, 2.4 ] } orbit_diag(8.2);
	push @spots, map { [ @$_, 2.0 ] } d4(17.4 * cos($PI / 8), 17.4 * sin($PI / 8));
	my $spotAt = sub {
		my ($x, $z, $grow) = @_;
		for my $s (@spots) { return 1 if hyp($x - $s->[0], $z - $s->[1]) <= $s->[2] + $grow }
		return 0;
	};
	fill(-$Rc - 1, $Rc + 1, $yb - 4, $TOP, -$Rc - 1, $Rc + 1, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $th = atan2($z, $x);
		my $q = $d / $outline->($th);
		return undef if $q > 1;
		my $lo = floor($lower->($q) + 0.5);
		my $hi = floor($upper->($q) + 0.5);
		return undef if $y < $lo || $y > $hi + 1;
		if ($y == $hi + 1) {
			# Spots stand a voxel proud of the cap.
			return $spotAt->($x, $z, -0.9) ? $spot : undef;
		}
		if ($y >= $hi - 1) {
			return $spot if $spotAt->($x, $z, 0);
			return $q > 0.9 ? $rim : $cap;
		}
		return $q > 0.92 ? $rim : $cap if $q > 0.93 || $y > $lo + 1;
		return undef if $d <= $rs->($y) - 0.5;
		my $on = gill($th, $d < 11 ? 24 : 48);
		return $on ? $gill : ($y == $lo ? undef : $gap);
	});
	# Glowing drops gathering under the eight lobes of the rim.
	for my $p ((orbit_axis($Rc * 0.95)), (map { [ $_->[0] * $Rc * 0.95 / sqrt(2), $_->[1] * $Rc * 0.95 / sqrt(2) ] } orbit_diag(1))) {
		my $ylo = floor($lower->(0.95) + 0.5);
		vox($p->[0], $ylo - 1, $p->[1], $drop);
	}

	# Small glowshrooms between the roots.
	for my $p (orbit_axis(7.0)) {
		my ($bx, $bz) = @$p;
		cone(y0 => 0, y1 => 4, r0 => 0.9, r1 => 0.7, ox => $bx, oz => $bz, c => $stem);
		dome(cy => 4.2, r => 1.9, ry => 1.5, ox => $bx, oz => $bz, c => $cap);
		field(4, 4, sub { hyp($_[0] - $bx, $_[2] - $bz) <= 1.6 && hyp($_[0] - $bx, $_[2] - $bz) > 0.8 }, $gill);
	}
});

art('TallGlowshroom', biome => 'MushroomGrotto', anchor => 'floor', talls => [ 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my $stem = tex('gshroom_stem');
	my $cap = tex('gshroom_cap');
	my $rim = tex('gshroom_rim');
	my $spot = pal(spot => '7ccaf0', '8ad6f6', '70bce8');
	my $gill = glow(gill => 0x26, 0x7c, 0xe6);
	my $gap = solid(gap => 0x18, 0x2c, 0x6a);
	# A tall bell: pointed, its rim falling below the gills.
	my $Rc = 6.9;
	my $capH = $t == 2 ? 9 : 10;
	my $yb = $TOP - $capH;
	my $upper = sub { my $q = shift; return $yb + $capH * (1 - $q**1.7) };
	my $lower = sub { my $q = shift; return $yb + 1.6 * (1 - $q) - 2.4 * $q**5 };
	# Spots: one on the crown, four round the shoulder, four lower on the
	# diagonals, each centred on the cap's surface.
	my @spots = ([ 0, $TOP, 0 ]);
	for my $set ([ [ orbit_axis(1) ], 0.5 ], [ [ orbit_diag(1) ], 0.78 ]) {
		my ($dirs, $q) = @$set;
		for my $p (@$dirs) {
			my $n = hyp(@$p);
			push @spots, [ $q * $Rc * $p->[0] / $n, $upper->($q) - 0.3, $q * $Rc * $p->[1] / $n ];
		}
	}
	fill(-7.5, 7.5, $yb - 3, $TOP, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $th = atan2($z, $x);
		my $q = $d / ($Rc * (0.95 + 0.05 * abs(cos(4 * $th))));
		return undef if $q > 1;
		my ($lo, $hi) = (floor($lower->($q) + 0.5), floor($upper->($q) + 0.5));
		return undef if $y < $lo || $y > $hi;
		# The outer shell: spots are round patches on it (3D distance), so the
		# steep sides of the bell do not stretch them into stripes.
		my $shell = $y >= $hi - 1 || $y > $upper->(($d + 1.1) / $Rc);
		if ($shell && $y > $lo + 1) {
			for my $sp (@spots) {
				return $spot if ($x - $sp->[0])**2 + ($y - $sp->[1])**2 + ($z - $sp->[2])**2 <= 1.6;
			}
			return $q > 0.85 ? $rim : $cap if $y >= $hi - 1;
		}
		return $q > 0.86 ? $rim : $cap if $q > 0.87 || $y > $lo + 1;
		return undef if $d < 1.7;
		return gill($th, 16) ? $gill : ($y == $lo ? undef : $gap);
	});
	# A slender stem with a skirt two thirds up, and a root swelling.
	my $stemTop = $yb + 2;
	fill(-4, 4, 0, $stemTop, -4, 4, sub {
		my ($x, $y, $z) = @_;
		my $r = 1.75 + 0.25 * sin($y / $stemTop * $PI) + ($y < 3 ? 1.2 * (1 - $y / 3)**2 : 0);
		return hyp($x, $z) <= $r ? $stem : undef;
	});
	my $ring = solid(ring => 0xd2, 0xe0, 0xf4);
	my $yr = int($stemTop * 0.68);
	fill(-4.5, 4.5, $yr - 2, $yr, -4.5, 4.5, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $out = 2.4 + 0.9 * ($yr - $y);
		return $d <= $out && $d > $out - 1.0 || ($y == $yr && $d <= $out) ? $ring : undef;
	});
	# Four little ones at its foot.
	for my $p (orbit_diag(4.6)) {
		my ($bx, $bz) = @$p;
		cone(y0 => 0, y1 => 3, r0 => 0.8, r1 => 0.7, ox => $bx, oz => $bz, c => $stem);
		dome(cy => 3.4, r => 1.7, ry => 1.3, ox => $bx, oz => $bz, c => $cap);
		field(3, 3, sub { my $e = hyp($_[0] - $bx, $_[2] - $bz); $e <= 1.5 && $e > 0.7 }, $gill);
	}
	dome(cy => -0.5, r => 3.4, ry => 1.6, c => tex('mycelium'));
});

art('GlowshroomCluster', biome => 'MushroomGrotto', anchor => 'floor', talls => [1], body => sub {
	my $stem = tex('gshroom_stem');
	my $cap = tex('gshroom_cap');
	my $spot = pal(spot => '7ccaf0', '8ad6f6', '70bce8');
	my $gill = glow(gill => 0x26, 0x7c, 0xe6);
	my $gap = solid(gap => 0x18, 0x2c, 0x6a);
	# A patch of mycelium, ragged at its edge.
	field(0, 1, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		return $d <= ($y ? 5.4 : 7.0) - 1.2 * snoise($x, $y, $z, 4);
	}, tex('mycelium'));
	# A mushroom: stem from (bx, 0, bz) leaning out to the cap at (cx, cy, cz).
	my $shroom = sub {
		my ($bx, $bz, $cx, $cy, $cz, $sr, $r, $ry) = @_;
		cap(P($bx, 0, $bz), P($cx, $cy, $cz), $sr * 1.15, $sr, $stem);
		fill($cx - $r - 1, $cx + $r + 1, $cy - 1, $cy + $ry + 1, $cz - $r - 1, $cz + $r + 1, sub {
			my ($x, $y, $z) = @_;
			my $d = hyp($x - $cx, $z - $cz) / $r;
			my $v = ($y - $cy + 0.3) / $ry;
			return undef if $y < $cy || $d * $d + $v * $v > 1;
			if ($y == $cy) {
				return $cap if $d > 0.82;
				return undef if $d * $r < $sr;
				return gill(atan2($z - $cz, $x - $cx), 16) ? $gill : $gap;
			}
			return $cap;
		});
	};
	$shroom->(0, 0, 0, 9, 0, 1.35, 4.6, 3.6);
	fill(-1.5, 1.5, 12, 13, -1.5, 1.5, sub { hyp($_[0], $_[2]) <= 1.3 ? $spot : undef });
	for my $p (orbit_diag(1)) {
		$shroom->(3.0 * $p->[0], 3.0 * $p->[1], 4.0 * $p->[0], 5, 4.0 * $p->[1], 0.95, 2.6, 2.1);
	}
	for my $p (orbit_axis(1)) {
		$shroom->(5.6 * $p->[0], 5.6 * $p->[1], 6.0 * $p->[0], 2, 6.0 * $p->[1], 0.6, 1.4, 1.2);
	}
});

art('SporeVeil', biome => 'MushroomGrotto', anchor => 'ceiling', talls => [ 1, 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my $web = tex('mycelium_web');
	my $thread = pal(thread => '5c78c4', '6a86ce', '506cb6');
	my $bead = pal(bead => '3e62b8', '4a70c4', '35579f');
	my $spore = glow(spore => 0x30, 0x9a, 0xee);
	# The mat on the ceiling: a knot, and threads creeping out from it.
	field($TOP, $TOP, sub {
		my ($dx, $dz) = (abs $_[0], abs $_[2]);
		my $d = hyp($dx, $dz);
		return 0 if $d > 7.2;
		return 1 if $d < 3.2 + 1.2 * snoise($_[0], 0, $_[2], 8);
		return $dx <= 0.6 || $dz <= 0.6 || abs($dx - $dz) <= 0.7;
	}, $web);
	cone(y0 => $TOP, y1 => $TOP - 2, r0 => 2.4, r1 => 1.2, c => $web);

	# Hairs of mycelium, each drifting outward as it hangs, spores beaded
	# along it, a glowing drop at its end. Lengths and drift differ by ring:
	# four long close in on the diagonals, eight beside them, four short
	# far out on the axes.
	my @rings = (
		[ [ orbit_diag(1.5) ], 0.9, 1.2, 0 ],
		[ [ d4(3.5, 1.5) ], 0.66, 2.4, 3 ],
		[ [ orbit_axis(5.5) ], 0.42, 1.4, 1 ],
	);
	for my $ring (@rings) {
		my ($starts, $frac, $drift, $phase) = @$ring;
		my $len = max(3, int($frac * $H) - 1);
		my $end = $TOP - $len;
		for my $s (@$starts) {
			my $rho = hyp(@$s);
			my ($ux, $uz) = ($s->[0] / $rho, $s->[1] / $rho);
			my $at = sub { my $k = shift; my $r = $rho + $drift * $k**1.6; return ($r * $ux, $TOP - $k * $len, $r * $uz) };
			path6([ map { [ $at->($_ / (3 * $len)) ] } 0 .. 3 * $len ], $thread);
			# Spores: a bead every five or six rows, glowing on its underside.
			for (my $y = $TOP - 3 - $phase; $y > $end + 2; $y -= 5 + ($phase % 2)) {
				my ($bx, undef, $bz) = $at->(($TOP - $y) / $len);
				vox($bx + $_->[0], $y, $bz + $_->[1], $bead) for ([ 0, 0 ], [ 1, 0 ], [ -1, 0 ], [ 0, 1 ], [ 0, -1 ]);
				vox($bx, $y - 1, $bz, $spore);
			}
			my ($ex, undef, $ez) = $at->(1);
			vox($ex, $end + 1, $ez, $bead);
			vox($ex, $end, $ez, $spore);
			vox($ex, $end - 1, $ez, $spore) if $end > 1;
		}
	}
	# The veil: a few threads sagging between neighbouring hairs near the top.
	for my $a (orbit_diag(1.5)) {
		for my $b (d4(3.5, 1.5)) {
			next if hyp($a->[0] - $b->[0], $a->[1] - $b->[1]) > 2.6;
			path6([ map { my $f = $_ / 10; [ lerp($a->[0], $b->[0], $f), $TOP - 3 - 2.2 * sin($PI * $f), lerp($a->[1], $b->[1], $f) ] } 0 .. 10 ], $thread);
		}
	}
});

# ======================================================== Glacial Rift
# Clear old ice: faceted spires and huge rippled icicles, pale crystals in
# frosted rock, and something long dead locked in a block of ice.

DecorKit::retex(frost_snow    => 'snow',  'e2f0f8', 'f2f8fc');
DecorKit::retex(permafrost    => 'stone', '86939e', '97a4ae');
DecorKit::retex(rime          => 'snow',  'c8e2f2', 'd8ecf8');

# Octagon corners: where the two terms of the 'oct' metric meet.
sub oct_corner { my ($u, $v) = @_; my ($a, $b) = (abs $u, abs $v); my $m = $a > $b ? $a : $b; return abs($m - ($a + $b) / 1.3) < 0.45 }

art('IceSpire', biome => 'GlacialRift', anchor => 'floor', talls => [ 2, 3, 4 ], parts => { Ice => 0.15 }, body => sub {
	my ($t, $H, $TOP) = @_;
	# A drift of frost round the foot.
	field(0, 3, sub {
		my ($x, $y, $z) = @_;
		return hyp($x, $z) <= 7.3 - 1.7 * $y - 1.3 * snoise($x, $y, $z, 6);
	}, tex('frost_snow'));
	part('Ice', 'Body', [ 0, 0, 0 ], 'Ice');
	my $ice = ramp(spire => 8, '4a88cc', '5e9ad6', '78b0e4', '98c8f0', 'bcdef8', 'dcf0fe');
	my $facet = ramp(spire_hi => 5, '86bcec', 'a8d2f4', 'cce6fa', 'eaf6ff');
	# Glacier ice is laid down in layers: every few rows a little deeper.
	my $col = sub {
		my ($k) = @_;
		return sub {
			my ($tt, $q, $u, $v, $x, $y, $z) = @_;
			return $facet->($tt, $x, $y, $z) if $q > 0.72 && oct_corner($u, $v);
			return $ice->($tt * 0.9 + 0.1 * $k - ((int($y / 6) % 2) ? 0.07 : 0), $x, $y, $z);
		};
	};
	xtal(base => [ 0, 0, 0 ], len => int($TOP * 0.5), tip => $TOP - int($TOP * 0.5), r => 4.7, r1 => 3.5, sink => 0, c => $col->(0.1));
	for my $p (orbit_diag(3.4)) {
		xtal(base => [ $p->[0], 0, $p->[1] ], dir => [ 0.18 * $p->[0] / 3.4, 1, 0.18 * $p->[1] / 3.4 ],
			len => 5 + $t, tip => 5 + $t, r => 1.9, r1 => 1.5, sink => 0, c => $col->(0.3));
	}
	for my $p (orbit_axis(5.6)) {
		xtal(base => [ $p->[0], 0, $p->[1] ], dir => [ 0.1 * $p->[0] / 5.6, 1, 0.1 * $p->[1] / 5.6 ],
			len => 2, tip => 3 + $t, r => 1.3, sink => 0, c => $col->(0.45));
	}
});

art('GiantIcicle', biome => 'GlacialRift', anchor => 'ceiling', talls => [ 2, 3, 4 ], parts => { Ice => 0.2 }, body => sub {
	my ($t, $H, $TOP) = @_;
	my $frost = tex('frost_snow');
	# Rime on the ceiling, and the frosted root the icicle grew from.
	field($TOP, $TOP, sub { hyp($_[0], $_[2]) <= 6.4 + 1.1 * snoise($_[0], 0, $_[2], 7) }, $frost);
	cone(y0 => $TOP, y1 => $TOP - 3, r0 => 6.0, r1 => 4.7, pow => 0.6, c => $frost);
	part('Ice', 'Body', [ 0, 0, 0 ], 'Ice');
	my $ice = ramp(icicle => 7, 'cfe8f8', 'b0d8f2', '90c4ec', '74b0e4', '5c9cda');
	# An icicle hanging from (ox, oz): radius r at the root, rippled every
	# five rows the way dripping water freezes.
	my $icicle = sub {
		my ($ox, $oz, $r, $tip, $root) = @_;
		fill($ox - $r - 1, $ox + $r + 1, $tip, $root, $oz - $r - 1, $oz + $r + 1, sub {
			my ($x, $y, $z) = @_;
			my $k = ($root - $y) / ($root - $tip);
			my $rr = ($r - 0.45) * (1 - $k)**0.95 + 0.45;
			$rr *= 1 + 0.09 * sin($y * 1.26) if $k < 0.85;
			return hyp($x - $ox, $z - $oz) <= $rr ? $ice->($k, $x, $y, $z) : undef;
		});
	};
	$icicle->(0, 0, 4.9, 1, $TOP - 2);
	$icicle->($_->[0], $_->[1], 2.1, $TOP - int(0.55 * $H), $TOP - 1) for orbit_diag(3.5);
	$icicle->($_->[0], $_->[1], 1.4, $TOP - int(0.3 * $H), $TOP - 1) for orbit_axis(5.6);
	$icicle->($_->[0], $_->[1], 1.0, $TOP - 4 - $t, $TOP - 1) for d4(5.0 * cos($PI / 8) + 0.6, 5.0 * sin($PI / 8) + 0.6);
});

art('GlacialCrystal', biome => 'GlacialRift', anchor => 'floor', talls => [1], body => sub {
	# A knuckle of frozen ground, frost lying on its top.
	my $ground = tex('permafrost');
	my $frost = tex('rime');
	fill(-7.5, 7.5, 0, 4, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		my $h = 3.2 * (1 - (hyp($x, $z) / 6.9)**2) - 0.8 * snoise($x, 0, $z, 2);
		return undef if $y > $h;
		return $y > $h - 1 ? $frost : $ground;
	});
	my $body = ramp(gcrys => 6, '4aa6cc', '62bcdc', '86d2ea', 'ace4f4', 'd2f4fc');
	my $tipc = glow(gcrys_tip => 0x24, 0xa8, 0xd8);
	my $col = sub {
		my ($tt, $q, $u, $v, $x, $y, $z) = @_;
		return $tipc if $tt > 0.9;
		return $body->(min(1, $tt + ($q > 0.7 && oct_corner($u, $v) ? 0.3 : 0)), $x, $y, $z);
	};
	xtal(base => [ 0, 0, 0 ], len => 9, tip => 5, r => 2.1, c => $col);
	for my $p (orbit_diag(1.5)) {
		xtal(base => [ $p->[0], 1, $p->[1] ], dir => [ 0.45 * $p->[0] / 1.5, 1, 0.45 * $p->[1] / 1.5 ], len => 5.5, tip => 3, r => 1.4, c => $col);
	}
	for my $p (orbit_axis(2.6)) {
		xtal(base => [ $p->[0], 0.5, $p->[1] ], dir => [ 0.85 * $p->[0] / 2.6, 1, 0.85 * $p->[1] / 2.6 ], len => 3.2, tip => 2.2, r => 1.05, c => $col);
	}
});

art('FrozenRemains', biome => 'GlacialRift', anchor => 'floor', talls => [1], sym => 'x', parts => { Ice => 0.3 }, body => sub {
	# The block of ice the beast froze into, worn low: a squared slab with
	# soft corners and an uneven top. The bones show through it.
	part('Ice', 'Body', [ 0, 0, 0 ], 'Ice');
	my $ice = tex('rime');
	fill(-7.5, 7.5, 0, 6, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		my $s = (abs($x) / 7.3)**4 + (abs($z) / 7.3)**4;
		return undef if $s > 1;
		my $top = 3.7 + 0.9 * snoise($x, 0, $z, 12) - 1.4 * $s**2;
		return $y <= $top ? $ice : undef;
	});
	use_part('Body');
	my $bone = tex('bone');
	my $old = tex('bone', 0.8);
	my $frost = solid(bone_frost => 0xec, 0xf4, 0xf8);
	my $dark = solid(socket => 0x2e, 0x30, 0x3a);
	# The spine, half sunk, running back from the skull.
	box(-1, 2, -8, 0, 3, 2, $old);
	# Ribs: pairs arching up out of the ice and curling in, their tips not
	# quite meeting overhead; smaller toward the tail (-Z).
	my @rib = ([ 1.0, 3 ], [ 4.2, 4.4 ], [ 6.0, 7.0 ], [ 6.3, 9.8 ], [ 5.3, 12.2 ], [ 3.4, 13.4 ], [ 1.9, 13.2 ]);
	for my $r ([ 1, 1.0 ], [ -2, 0.9 ], [ -5, 0.78 ]) {
		my ($z, $k) = @$r;
		for my $s (1, -1) {
			my @pts = map { [ $s * $_->[0] * (0.7 + 0.3 * $k) - 0.5, 2 + ($_->[1] - 2) * $k, $z ] } @rib;
			chain(\@pts, [ 0.7, 0.62, 0.58, 0.55, 0.55, 0.55, 0.5 ], sub { $_[1] >= 2 + 10.6 * $k ? $frost : $bone->(@_) });
		}
	}
	# The skull at +Z, resting on the ice: brow, long snout, dark sockets.
	ell(-0.5, 5.6, 4.6, 2.6, 2.3, 2.5, $bone);
	box(-2, 3, 6, 1, 5, 7, $bone);
	box(-3, 7, 5, 2, 7, 6, $old);
	box($_, 5, 6, $_, 6, 7, $dark) for (-3, 2);
	box($_, 4, 7, $_, 4, 7, $dark) for (-1, 0);
	painting(sub { field(7, 8, sub { $_[2] > 2 }, $frost) });
	# Horns sweeping out, up and forward, ridged, rimed at the tips.
	for my $s (1, -1) {
		chain([ map { [ $s * $_->[0] - 0.5, $_->[1], $_->[2] ] } [ 2.4, 7.0, 4.0 ], [ 4.2, 8.2, 3.4 ], [ 5.8, 10.0, 3.6 ], [ 6.4, 12.2, 4.8 ], [ 5.9, 13.8, 6.2 ], [ 4.8, 14.4, 6.8 ] ],
			[ 1.2, 1.05, 0.9, 0.75, 0.6, 0.5 ], sub { $_[1] >= 13 ? $frost : $_[1] % 2 ? $old->(@_) : $bone->(@_) });
	}
});

# ======================================================== Magma Depths
# Black basalt with molten seams: hexagonal columns cracked at the foot,
# little vents, ember crystals and drips whose tips are still liquid.

DecorKit::retex(basalt_col   => 'stone', '4a4754', '56535f');
DecorKit::retex(basalt_edge  => 'stone', '686474', '74707f');
DecorKit::retex(basalt_top   => 'stone', '7a7684', '86828f');
DecorKit::retex(ash          => 'sand',  '6c6560', '7a726c', '5c5552');

sub magma_hot { glow(magma_hot => 0xf0, 0x66, 0x12) }
sub magma_warm { glow(magma_warm => 0xc8, 0x36, 0x0e) }
sub magma_crust { solid(magma_crust => 0x7c, 0x24, 0x14) }

# Hexagon corners for the 'hex' metric: the two on the u axis, the four at 60 degrees.
sub hex_corner { my ($u, $v) = @_; return abs($v) < 0.5 || abs(abs($v) / 0.8660254 - (abs($u) + abs($v) * 0.5773503)) < 0.45 }

art('BasaltColumn', biome => 'MagmaDepths', anchor => 'floor', talls => [ 2, 3, 4 ], sym => 'quad', body => sub {
	my ($t, $H, $TOP) = @_;
	my ($rock, $rock2, $edge, $top) = (tex('basalt_col'), tex('basalt_col', 0.88), tex('basalt_edge'), tex('basalt_top'));
	my ($hot, $warm, $crust) = (magma_hot(), magma_warm(), magma_crust());
	# A causeway in little: hexagonal columns huddled at stepped heights.
	# [centre x, centre z, radius, height, joint phase, seep rows]
	my @cols = (
		[ 0, 0, 4.1, $TOP, 0, 10 + 2 * $t ],
		(map { [ $_, 0, 2.1, int(0.62 * $H), 4, 0 ] } (5.4, -5.4)),
		(map { [ 0, $_, 2.1, int(0.4 * $H), 7, 0 ] } (5.5, -5.5)),
		(map { [ $_->[0], $_->[1], 1.9, int(0.2 * $H) + 2, 2, 0 ] } ([ 4.6, 4.4 ], [ -4.6, 4.4 ], [ 4.6, -4.4 ], [ -4.6, -4.4 ])),
	);
	my $inColumn = sub {
		my ($x, $z) = @_;
		for my $c (@cols) { return 1 if shape_metric('hex', $x - $c->[0], $z - $c->[1]) <= $c->[2] + 0.2 }
		return 0;
	};
	for my $c (@cols) {
		my ($cx, $cz, $R, $h, $phase, $seep) = @$c;
		# Drums: cut by a cross-joint every eleven rows, each a shade off the
		# next; the top bevelled. Magma creeps up the slanted corner edges.
		fill($cx - $R - 1, $cx + $R + 1, 0, $h, $cz - $R - 1, $cz + $R + 1, sub {
			my ($x, $y, $z) = @_;
			my ($u, $v) = ($x - $cx, $z - $cz);
			my $drum = int(($y + $phase) / 11);
			my $joint = ($y + $phase) % 11 == 10 && $y < $h - 2;
			my $rr = $R + ($drum % 2 ? -0.15 : 0.15) - ($joint ? 0.8 : 0) - ($y >= $h ? 0.9 : 0);
			my $m = shape_metric('hex', $u, $v);
			return undef if $m > $rr;
			return $top if $y >= $h;
			my $outer = $m > $rr - 0.9;
			if ($outer && hex_corner($u, $v)) {
				if ($seep && abs($v) >= 0.5) {
					return $hot if $y < 0.4 * $seep;
					return $warm if $y < 0.75 * $seep;
					return $crust if $y < $seep;
				}
				return $edge;
			}
			return $drum % 2 ? $rock2 : $rock;
		});
	}
	# Magma glowing up through the gaps between the columns.
	field(0, 1, sub {
		my ($x, $y, $z) = @_;
		return 0 if $inColumn->($x, $z);
		return shape_metric('hex', $x, $z) < 7.6 - 2 * $y;
	}, sub { $_[1] ? $warm : $hot });
});

art('MagmaVent', biome => 'MagmaDepths', anchor => 'floor', talls => [1], body => sub {
	my ($rock, $ash) = (tex('basalt_col'), tex('ash'));
	my ($hot, $warm, $crust) = (magma_hot(), magma_warm(), magma_crust());
	my $pool = glow(magma_pool => 0xff, 0x8a, 0x1e);
	# A squat cone, its rim broken into eight teeth, a crater of magma inside.
	fill(-7.5, 7.5, 0, 11, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $th = atan2($z, $x);
		my $rimTop = 9 + 0.9 * cos(8 * $th);
		return undef if $y > $rimTop;
		my $r = 3.6 + 3.9 * (1 - $y / 10)**1.7;
		# Lava has run down the cone on the diagonals, standing a little proud.
		my $flow = cos(4 * $th) < -0.9;
		return undef if $d > $r + ($flow ? 0.7 : 0);
		my $inner = 2.3 + 0.35 * ($y - 6);
		return undef if $y > 6 && $d < $inner;
		return $pool if $y == 6 && $d < $inner + 0.6;
		return $hot if $y == 7 && $d < $inner + 1.0;
		if ($flow && $d > $r - 1.0) {
			return $y > 6 ? $hot : $y > 3 ? $warm : $crust;
		}
		return $y < 3 ? $ash : $rock;
	});
	# Loose rocks thrown out round it.
	dome(cy => 0.3, r => 1.5, ry => 1.4, ox => $_->[0], oz => $_->[1], c => $rock) for orbit_axis(6.4);
});

art('EmberCrystal', biome => 'MagmaDepths', anchor => 'floor', talls => [1], body => sub {
	my $rock = tex('basalt_col');
	my $warm = magma_warm();
	# A block of basalt the crystals split open, molten in the splits.
	fill(-7.5, 7.5, 0, 4, -7.5, 7.5, sub {
		my ($x, $y, $z) = @_;
		my $m = shape_metric('oct', $x, $z);
		my $h = 3.4 * (1 - ($m / 6.8)**2.2);
		return undef if $y > $h;
		my $th = atan2(abs($z), abs($x));
		return $warm if $y >= $h - 1 && abs($th - $PI / 8) < 0.12 && $m > 2.5;
		return $warm if $y >= $h - 1 && abs($th - 3 * $PI / 8) < 0.12 && $m > 2.5;
		return $rock;
	});
	my $body = ramp(ember => 7, '6a1610', '9a2412', 'c83a14', 'e8601c', 'f8902c', 'ffb04a');
	my $tipc = glow(ember_tip => 0xe8, 0x5a, 0x12);
	my $col = sub {
		my ($tt, $q, $u, $v, $x, $y, $z) = @_;
		return $tipc if $tt > 0.88;
		my $edge = $q > 0.65 && (abs($u) < 0.5 || abs($v) < 0.5);
		return $body->(min(1, $tt * 0.9 + ($edge ? 0.25 : 0)), $x, $y, $z);
	};
	xtal(base => [ 0, 0, 0 ], len => 8, tip => 7, r => 2.6, shape => 'diamond', c => $col);
	for my $p (orbit_diag(1.6)) {
		xtal(base => [ $p->[0], 1.5, $p->[1] ], dir => [ 0.6 * $p->[0] / 1.6, 1, 0.6 * $p->[1] / 1.6 ], len => 4.5, tip => 3.6, r => 1.7, shape => 'diamond', spin => $PI / 4, c => $col);
	}
	for my $p (orbit_axis(2.6)) {
		xtal(base => [ $p->[0], 1, $p->[1] ], dir => [ $p->[0] / 2.6, 0.9, $p->[1] / 2.6 ], len => 2.4, tip => 2.4, r => 1.2, shape => 'diamond', c => $col);
	}
});

art('MagmaDrip', biome => 'MagmaDepths', anchor => 'ceiling', talls => [ 1, 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my ($rock, $edge) = (tex('basalt_col'), tex('basalt_edge'));
	my ($hot, $warm, $crust) = (magma_hot(), magma_warm(), magma_crust());
	my $char = solid(magma_char => 0x4c, 0x1e, 0x18);
	cone(y0 => $TOP, y1 => $TOP - 3, r0 => 6.6, r1 => 4.4, pow => 0.6, c => $rock);
	# How hot the rock is by how far it is above the tip.
	my $heat = sub { my $d = shift; return $d <= 1 ? $hot : $d <= 3 ? $warm : $d <= 5 ? $crust : $d <= 8 ? $char : undef };
	my $drip = sub {
		my ($ox, $oz, $r, $tip, $ribs) = @_;
		fill($ox - $r - 1.5, $ox + $r + 1.5, $tip, $TOP - 1, $oz - $r - 1.5, $oz + $r + 1.5, sub {
			my ($x, $y, $z) = @_;
			my $k = ($TOP - 1 - $y) / ($TOP - 1 - $tip);
			my $rr = ($r - 0.5) * (1 - $k)**0.85 + 0.5;
			# Flowstone ribs down the upper part.
			my $rib = $ribs && $k < 0.8 && cos(8 * atan2($z - $oz, $x - $ox)) > 0.45;
			$rr += 0.55 if $rib;
			return undef if hyp($x - $ox, $z - $oz) > $rr;
			return $heat->($y - $tip) // ($rib ? $edge : $rock);
		});
	};
	my $tipY = 3;
	$drip->(0, 0, 4.4, $tipY, 1);
	# A drop about to fall.
	fill(-1, 1, 0, 1, -1, 1, sub { $hot });
	$drip->($_->[0], $_->[1], 1.7, $TOP - int(0.45 * $H), 0) for orbit_diag(3.7);
});

# ===================================================== Prismatic Geode
# A jewel box: crystals violet at the root shading to pink and to cyan,
# faceted, half see-through, growing out of white calcite.

DecorKit::retex(calcite   => 'stone', 'dedad0', 'eae7de');
DecorKit::retex(druse     => 'snow',  '9a6cdc', 'ae84e8');

# A crystal colourer: a ramp along the crystal, its diagonal facets a step
# lighter than the square ones (so the faces read), a glowing point.
sub gem {
	my ($ramp, $tipc, $tipAt) = @_;
	return sub {
		my ($tt, $q, $u, $v, $x, $y, $z) = @_;
		return $tipc if $tipc && $tt > $tipAt;
		my ($a, $b) = (abs $u, abs $v);
		my $m = $a > $b ? $a : $b;
		my $diag = ($a + $b) / 1.3 > $m;
		return $ramp->(min(1, $tt + ($diag && $q > 0.6 ? 0.12 : 0)), $x, $y, $z);
	};
}

sub calcite_crust {
	my ($r, $h) = @_;
	my $c = tex('calcite');
	fill(-$r - 1, $r + 1, 0, $h + 2, -$r - 1, $r + 1, sub {
		my ($x, $y, $z) = @_;
		my $d = hyp($x, $z);
		my $top = $h * (1 - ($d / $r)**2) + 0.9 * cos(1.3 * $x) * cos(1.3 * $z) - 0.4;
		return $y <= $top && $d <= $r ? $c : undef;
	});
}

art('GiantPrism', biome => 'PrismaticGeode', anchor => 'floor', footprint => 1, talls => [ 3, 4 ], parts => { Glass => 0.15 }, body => sub {
	my ($t, $H, $TOP) = @_;
	calcite_crust(10.5, 5);
	part('Glass', 'Body', [ 0, 0, 0 ], 'Glass');
	my $vp = ramp(gem_vp => 8, '5426a4', '7034c8', '9446de', 'b85ae4', 'd872e4', 'ec96ea', 'f8c2f2');
	my $vc = ramp(gem_vc => 8, '4c2496', '5c3cc0', '5266d6', '4a94e2', '58bcec', '8cdcf4', 'c0f0fc');
	my $pk = ramp(gem_pk => 6, '8030b0', 'ac46cc', 'd064dc', 'ea8ce6', 'f8bcf2');
	my $neon_pink = glow(gem_tip_pink => 0xd0, 0x48, 0xc4);
	my $neon_cyan = glow(gem_tip_cyan => 0x30, 0xae, 0xe6);
	# The great point in the middle.
	my $tip = $t == 3 ? 14 : 17;
	xtal(base => [ 0, 0, 0 ], len => $TOP - $tip, tip => $tip, r => 7.2, r1 => 6.4, sink => 0, c => gem($vp, $neon_pink, 0.95));
	# Four big ones leaning out on the diagonals, four on the axes, eight small.
	for my $p (orbit_diag(1)) {
		my $L = int(0.62 * $H);
		xtal(base => [ 3.5 * $p->[0], 2, 3.5 * $p->[1] ], dir => [ 0.42 * $p->[0], 1, 0.42 * $p->[1] ], len => $L - 9, tip => 9, r => 4.4, r1 => 3.8, c => gem($vc, $neon_cyan, 0.94));
	}
	for my $p (orbit_axis(1)) {
		my $L = int(0.42 * $H);
		xtal(base => [ 5 * $p->[0], 1.5, 5 * $p->[1] ], dir => [ 0.62 * $p->[0], 1, 0.62 * $p->[1] ], len => $L - 6, tip => 6, r => 3.3, r1 => 2.9, c => gem($pk));
	}
	for my $p (d4(6.2, 2.6)) {
		my $n = hyp(@$p);
		my $L = int(0.22 * $H);
		xtal(base => [ $p->[0], 1, $p->[1] ], dir => [ 0.9 * $p->[0] / $n, 1, 0.9 * $p->[1] / $n ], len => $L - 4, tip => 4, r => 2.2, c => gem($vc));
	}
});

art('PrismCluster', biome => 'PrismaticGeode', anchor => 'floor', talls => [ 1, 2 ], parts => { Glass => 0.15 }, body => sub {
	my ($t, $H, $TOP) = @_;
	calcite_crust(6.4, 2.4);
	part('Glass', 'Body', [ 0, 0, 0 ], 'Glass');
	my $vp = ramp(gem_vp => 6, '5426a4', '7c3ad0', 'aa54e2', 'd87ae6', 'f6bcf2');
	my $vc = ramp(gem_vc => 6, '4c2496', '5a50c8', '4c8ce0', '5cc2ee', 'b8eefa');
	my $pk = ramp(gem_pk => 5, '8a34b4', 'bc54d4', 'e488e6', 'f8bcf2');
	my $neon_pink = glow(gem_tip_pink => 0xd0, 0x48, 0xc4);
	my $neon_cyan = glow(gem_tip_cyan => 0x30, 0xae, 0xe6);
	my $top = $t == 1 ? 14 : 29;
	xtal(base => [ 0, 0, 0 ], len => $top - 5, tip => 5, r => 1.95, sink => 0, c => gem($vp, $neon_pink, 0.9));
	for my $p (orbit_diag(1)) {
		my $L = $t == 1 ? 9 : 14;
		xtal(base => [ 1.4 * $p->[0], 1, 1.4 * $p->[1] ], dir => [ 0.35 * $p->[0], 1, 0.35 * $p->[1] ], len => $L - 3, tip => 3, r => 1.35, c => gem($vc, $neon_cyan, 0.86));
	}
	for my $p (orbit_axis(1)) {
		my $L = $t == 1 ? 5.5 : 7;
		xtal(base => [ 2.4 * $p->[0], 0.5, 2.4 * $p->[1] ], dir => [ 0.7 * $p->[0], 1, 0.7 * $p->[1] ], len => $L - 2, tip => 2, r => 1.05, c => gem($pk));
	}
});

art('PrismSpike', biome => 'PrismaticGeode', anchor => 'ceiling', talls => [ 1, 2, 3 ], parts => { Glass => 0.15 }, body => sub {
	my ($t, $H, $TOP) = @_;
	# Druse: the geode wall, crusted with tiny points.
	my $druse = tex('druse');
	my $sparkle = solid(druse_sparkle => 0xd8, 0xbc, 0xf8);
	field($TOP, $TOP, sub { hyp($_[0], $_[2]) <= 6.9 + 0.6 * snoise($_[0], 0, $_[2], 9) }, $druse);
	field($TOP - 1, $TOP - 1, sub { hyp($_[0], $_[2]) <= 6.2 && snoise($_[0], 1, $_[2], 4) < 0.5 }, sub {
		VoxLib::noise($_[0], $_[1], $_[2], 5) < 0.25 ? $sparkle : $druse->(@_) });
	part('Glass', 'Body', [ 0, 0, 0 ], 'Glass');
	my $vc = ramp(gem_vc => 7, '4c2496', '6a3cc4', '7a5ad6', '5a8ee2', '58bcec', 'a8e8f8');
	my $vp = ramp(gem_vp => 6, '5a2aa8', '8442d2', 'b05ade', 'd87ae6', 'f4b8f0');
	my $neon_cyan = glow(gem_tip_cyan => 0x30, 0xae, 0xe6);
	my $L = $TOP - 2;
	xtal(base => [ 0, $TOP, 0 ], dir => [ 0, -1, 0 ], len => int($L * 0.62), tip => $L - int($L * 0.62), r => 2.9, r1 => 2.5, sink => 0, c => gem($vc, $neon_cyan, 0.92));
	for my $p (orbit_diag(3.2)) {
		my $l = int(0.55 * $H);
		xtal(base => [ $p->[0], $TOP, $p->[1] ], dir => [ 0.1 * $p->[0] / 3.2, -1, 0.1 * $p->[1] / 3.2 ], len => $l - 3, tip => 3, r => 1.6, sink => 0, c => gem($vp));
	}
	for my $p (orbit_axis(4.6)) {
		my $l = int(0.3 * $H);
		xtal(base => [ $p->[0], $TOP, $p->[1] ], dir => [ 0.12 * $p->[0] / 4.6, -1, 0.12 * $p->[1] / 4.6 ], len => max(1, $l - 2), tip => 2, r => 1.1, sink => 0, c => gem($vc));
	}
});

# ===================================================== Starfall Hollow
# Where a star came down: a cracked meteorite with the star still burning
# inside, splinters of star crystal, dust that glitters as it falls.

sub star_core { glow(star_core => 0x5a, 0x94, 0xff) }
sub star_core2 { glow(star_core2 => 0x86, 0x78, 0xff) }

art('FallenStar', biome => 'StarfallHollow', anchor => 'floor', footprint => 1, talls => [ 2, 3 ], body => sub {
	my ($t, $H, $TOP) = @_;
	my ($R, $ry, $cy) = $t == 2 ? (16.5, 15, 13) : (18.5, 17, 16);
	my $rock = pal(meteor => '342f44', '3d3752', '2b2739');
	my $crust = pal(fusion => '211d2b', '282334');
	my $iron = solid(star_iron => 0xb4, 0xc2, 0xe6);
	my $lip = glow(star_lip => 0x38, 0x4e, 0xd0);
	my ($core, $core2) = (star_core(), star_core2());
	# A lumpy boulder: a squat ellipsoid, four lobes low on the diagonals,
	# four higher on the axes, its crown flattened where it struck.
	my @lobes = ([ 0, $cy, 0, $R, $ry ]);
	push @lobes, map { [ $_->[0], $cy - 0.3 * $ry, $_->[1], 0.55 * $R, 0.5 * $ry ] } orbit_diag(0.3 * $R);
	push @lobes, map { [ $_->[0], $cy + 0.15 * $ry, $_->[1], 0.5 * $R, 0.5 * $ry ] } orbit_axis(0.5 * $R);
	my $flat = $cy + 0.84 * $ry;
	my $depth = sub {
		my ($x, $y, $z) = @_;
		return 9 if $y > $flat;
		my $best = 9;
		for my $l (@lobes) {
			my ($lx, $ly, $lz, $lr, $lry) = @$l;
			my $e = sqrt((($x - $lx) / $lr)**2 + (($y - $ly) / $lry)**2 + (($z - $lz) / $lr)**2);
			$best = $e if $e < $best;
		}
		return $best - 0.04 * snoise($x / 2.5, $y / 2.5, $z / 2.5, 21);
	};
	# Cracks: eight running down from the crown (the four on the axes the
	# deepest, meeting at the top so it opens like a husk), and a girdle.
	my $crack = sub {
		my ($x, $y, $z, $grow) = @_;
		return 0 if $y < $cy - 0.25 * $ry;
		my $rho = hyp($x, $z);
		my $w = 0.55 + 0.6 * abs(sin(0.43 * $y + 0.3 * $rho)) + $grow;
		return 1 if min(abs $x, abs $z) < $w;
		return 1 if $y > $cy + 0.55 * $ry && abs(abs($x) - abs($z)) / 1.414 < 0.7 * $w;
		my $th = atan2($z, $x);
		return 1 if abs($y - ($cy + 2.5)) < 0.7 + $grow + 0.4 * abs(sin(3 * $th)) && cos(4 * $th) < -0.25;
		return 0;
	};
	# Dark thumbprints the fall melted into the crust.
	my @dents;
	for my $d ([ $PI / 8, 0.25 ], [ 3 * $PI / 8, 0.6 ], [ $PI / 8, -0.2 ]) {
		my ($az, $el) = @$d;
		push @dents, map { [ $R * cos($el) * $_->[0], $cy + $ry * sin($el), $R * cos($el) * $_->[1] ] } d4(cos($az), sin($az));
	}
	fill(-$R - 2, $R + 2, 0, $flat + 1, -$R - 2, $R + 2, sub {
		my ($x, $y, $z) = @_;
		my $e = $depth->($x, $y, $z);
		return undef if $e > 1;
		my $main = sqrt(($x / $R)**2 + (($y - $cy) / $ry)**2 + ($z / $R)**2);
		# The star inside, still burning.
		return (VoxLib::noise(floor($x), $y, floor($z), 4) < 0.3 ? $core2 : $core) if $main < 0.6;
		return undef if $crack->($x, $y, $z, 0);
		return $lip if $e < 0.9 && $crack->($x, $y, $z, 1.1);
		if ($e > 0.93) {
			for my $d (@dents) { return $crust if ($x - $d->[0])**2 + ($y - $d->[1])**2 + ($z - $d->[2])**2 < 10 }
			return $crust if $y >= $flat - 0.5;
		}
		return VoxLib::noise(floor($x), $y, floor($z), 9) < 0.05 ? $iron : $rock;
	});
	return unless $t == 3;
	# The tall one has burst: spears of star crystal through the crown.
	my $sc = ramp(starcrys => 6, '3f5cd0', '5a7ae4', '7c9cf2', 'a2bcfa', 'ccdcff');
	my $tipc = glow(star_tip => 0x5a, 0x96, 0xff);
	my $col = sub { my ($tt, $q, $u, $v, $x, $y, $z) = @_; $tt > 0.9 ? $tipc : $sc->(min(1, $tt + ($q > 0.6 && min(abs $u, abs $v) < 0.6 ? 0.25 : 0)), $x, $y, $z) };
	xtal(base => [ 0, $cy, 0 ], len => $TOP - $cy - 10, tip => 10, r => 4.4, shape => 'star', sink => 0, c => $col);
	for my $p (orbit_diag(1)) {
		xtal(base => [ 0, $cy, 0 ], dir => [ 0.62 * $p->[0], 0.85, 0.62 * $p->[1] ], len => 21, tip => 8, r => 3.0, shape => 'star', sink => 0, c => $col);
	}
});

art('StarShard', biome => 'StarfallHollow', anchor => 'floor', talls => [1], body => sub {
	my $rock = pal(meteor => '332e42', '3c3650', '2a2638');
	my $dust = pal(stardust => '4a4680', '56528e', '3e3a6c');
	my $glint = glow(glint => 0x7a, 0xa6, 0xff);
	my $speck = solid(speck => 0xd2, 0xdc, 0xff);
	# Stardust drifted round a chunk of the meteorite.
	field(0, 0, sub { hyp($_[0], $_[2]) <= 7.2 - 0.8 * snoise($_[0], 0, $_[2], 3) }, sub {
		my $n = VoxLib::noise($_[0], $_[1], $_[2], 13);
		$n < 0.04 ? $glint : $n < 0.12 ? $speck : $dust->(@_) });
	fill(-6, 6, 0, 4, -6, 6, sub {
		my ($x, $y, $z) = @_;
		my $h = 3.6 * (1 - (hyp($x, $z) / 5.4)**2) + 0.7 * snoise($x, 0, $z, 17);
		return $y <= $h && $y >= 1 ? $rock : undef;
	});
	my $sc = ramp(starcrys => 6, '3f5cd0', '5a7ae4', '7c9cf2', 'a2bcfa', 'ccdcff');
	my $tipc = glow(star_tip => 0x5a, 0x96, 0xff);
	my $col = sub {
		my ($tt, $q, $u, $v, $x, $y, $z) = @_;
		return $tipc if $tt > 0.86;
		return $sc->(min(1, $tt * 0.85 + ($q > 0.55 && min(abs $u, abs $v) < 0.6 ? 0.3 : 0)), $x, $y, $z);
	};
	xtal(base => [ 0, 1, 0 ], len => 8, tip => 6, r => 3.1, shape => 'star', c => $col);
	for my $p (orbit_diag(1.6)) {
		xtal(base => [ $p->[0], 1.5, $p->[1] ], dir => [ 0.6 * $p->[0] / 1.6, 1, 0.6 * $p->[1] / 1.6 ], len => 4.4, tip => 3.2, r => 1.9, shape => 'star', c => $col);
	}
});

art('StardustDrip', biome => 'StarfallHollow', anchor => 'ceiling', talls => [ 1, 2, 3 ], prune => 0, body => sub {
	my ($t, $H, $TOP) = @_;
	my $rock = pal(meteor => '332e42', '3c3650', '2a2638');
	my $iron = solid(star_iron => 0xb4, 0xc2, 0xe6);
	my $dust = pal(stardust => '5a5698', '6a66aa', '4a4682');
	my $speck = solid(speck => 0xd2, 0xdc, 0xff);
	my $glint = glow(glint => 0x7a, 0xa6, 0xff);
	# A knot of meteorite in the roof, veined with star iron.
	cone(y0 => $TOP, y1 => $TOP - 2, r0 => 5.4, r1 => 3.4, pow => 0.7, c => $rock);
	field($TOP - 1, $TOP, sub {
		my ($dx, $dz) = (abs $_[0], abs $_[2]);
		my $d = hyp($dx, $dz);
		return $d > 1.5 && $d < 5.6 && ($dx < 0.6 || $dz < 0.6 || abs($dx - $dz) < 0.7);
	}, $iron);
	# Threads of dust running down out of it, breaking into falling grains
	# toward their ends, a grain glinting here and there.
	my @rings = ([ [ orbit_diag(1.5) ], 0.88, 0.0 ], [ [ d4(3.5, 1.5) ], 0.62, 0.3 ], [ [ orbit_axis(5.5) ], 0.4, 0.6 ], [ [ orbit_diag(5.0) ], 0.24, 0.2 ]);
	my $n = 0;
	for my $ring (@rings) {
		my ($starts, $frac, $drift) = @$ring;
		my $len = max(3, int($frac * $H));
		for my $s (@$starts) {
			my $rho = hyp(@$s);
			my ($ux, $uz) = ($s->[0] / $rho, $s->[1] / $rho);
			for my $k (0 .. $len) {
				my $f = $k / $len;
				# Solid at first, then grains with gaps that widen as they fall.
				next if $f > 0.62 && $k % ($f > 0.85 ? 3 : 2);
				my $r = $rho + $drift * $f;
				my $y = $TOP - 1 - $k;
				my $h = VoxLib::noise($k, $len, $n, 31);
				vox($r * $ux, $y, $r * $uz, $k % 5 == 3 && $h < 0.45 ? ($f > 0.4 ? $glint : $speck) : $dust);
			}
		}
		$n++;
	}
});

1;
