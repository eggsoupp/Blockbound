# The Starfall Shrine: the town's wishing star, in the middle of the plaza.
# Symmetrical all round: a three-tier indigo dais engraved with a gold
# constellation circle, four candle obelisks on the axes, four curved
# moonstone claws on the diagonals reaching up toward the star with crystal
# tips, and a stepped pedestal holding a star-well of glowing violet light.
# High above it floats the star itself: a big, properly solid five-pointed
# star, bevelled front and back, bright at its heart and gold at its rim,
# with a ring of glints orbiting it and crystal shards circling the well.
# SpawnHub puts the prompt in the middle of the dais and the sparkle fields
# from the VFX pack.
#
# Parts: Body (dais, pedestal, well, claws, obelisks), Flames (candle flames,
# the only Neon besides the star's heart), Star, Rings, Shards (the last three
# move on the client: VillageAmbience).
use strict; use warnings;
use VoxLib; use DecorKit; use VillageKit;

sub floor_ { my $v = shift; return POSIX::floor($v) }

# A five-pointed star outline, points (x, y) around (cx, cy).
sub star_points {
	my ($cx, $cy, $ro, $ri) = @_;
	my @p;
	for my $i (0 .. 9) {
		my $a = 3.14159265 / 2 + $i * 3.14159265 / 5;
		my $r = $i % 2 ? $ri : $ro;
		push @p, [ $cx + $r * cos($a), $cy + $r * sin($a) ];
	}
	return \@p;
}

# Runs a block for each of the four quarter turns about the centre, handing
# it a function that turns (x, z) offsets into that quarter. The centre is
# the shared corner of voxels -1 and 0, so a turn is (x, z) -> (-1 - z, x).
sub fourfold {
	my ($block) = @_;
	for my $q (0 .. 3) {
		my $turn = sub {
			my ($x, $z) = @_;
			for (1 .. $q) { ($x, $z) = (-1 - $z, $x) }
			return ($x, $z);
		};
		$block->($turn);
	}
}

# Where the star floats, in voxels: its centre.
my $SY = 70;

asset('StarfallShrine', sub {
	my $deep = pal('deep', '2f3150', '35385a', '2a2c48');
	my $indigo = pal('indigo', '44476e', '4b4e78', '3e4166');
	my $moon = pal('moon', '9196aa', '9ca1b5', '868b9f');
	my $moonDark = pal('moonD', '6c7084', '74798d', '64687b');
	my $gold = pal('gold', 'd9a63c', 'e6b84f', 'c49230');
	my $rune = solid(rune => 150, 110, 230);
	my $runeSoft = solid(runeSoft => 110, 84, 180);
	my $wax = solid(wax => 240, 230, 204);
	my $flame = glow(flame => 255, 170, 70);
	my $crystal = solid(crystal => 176, 150, 255);
	my $crystalPale = solid(crystalPale => 214, 200, 255);
	my $well = glow(starwell => 150, 118, 255);
	my $wellPale = glow(starwellPale => 196, 176, 255);

	# ------------------------------------------------------------ dais
	disc(0, 0, 26, 26, 0, 1, $deep);
	disc(0, 0, 21, 21, 2, 3, $indigo);
	disc(0, 0, 15, 15, 4, 5, $moon);
	ring(0, 0, 11.6, 12.6, 5, 5, $gold);
	ring(0, 0, 19.2, 20, 3, 3, $gold);
	ring(0, 0, 24.4, 25.2, 1, 1, $gold);
	fourfold(sub {
		my ($t) = @_;
		# A ray on the axis and one on the diagonal across the middle tier.
		for my $r (13 .. 18) {
			my ($x, $z) = $t->(-1, -$r - 1);
			box($x, 3, $z, $x, 3, $z, $gold);
			my ($dx, $dz) = $t->(int(-$r * 0.707) - 1, int(-$r * 0.707) - 1);
			box($dx, 3, $dz, $dx, 3, $dz, $gold);
		}
		# Four-point star glyphs round the bottom tier.
		for my $at ([ -1, -23 ], [ -9, -21 ]) {
			for my $g ([ 0, 0 ], [ -1, 0 ], [ 1, 0 ], [ 0, -1 ], [ 0, 1 ]) {
				my ($x, $z) = $t->($at->[0] + $g->[0], $at->[1] + $g->[1]);
				box($x, 1, $z, $x, 1, $z, $gold);
			}
		}
	});

	# ------------------------------------------------------------ pedestal and star-well
	my @oct = map { my $a = $_ * 3.14159265 / 4 + 3.14159265 / 8; [ 5.6 * cos($a), 5.6 * sin($a) ] } 0 .. 7;
	prism('y', \@oct, 6, 17, $moon);
	for my $y (7, 16) { cyl('y', -0.5, -0.5, 6.1, $y, $y, $gold) }
	painting(sub {
		for my $y (10 .. 13) {
			box(-7, $y, -7, 6, $y, 6, sub {
				my ($x, $yy, $z) = @_;
				my $u = ($x + $z + 32) % 4;
				return ($yy == 10 || $yy == 13) ? $runeSoft : ($u == 0 ? $rune : undef);
			});
		}
	});
	# The bowl flares out above the pedestal and holds the glowing well.
	for my $y (18 .. 24) {
		my $r = 6 + ($y - 18) * 0.75;
		ring(0, 0, $r - 1.6, $r, $y, $y, $y == 24 ? $gold : $moon);
	}
	disc(0, 0, 5.5, 5.5, 18, 18, $moonDark);
	disc(0, 0, 9.2, 9.2, 22, 22, $well);
	disc(0, 0, 5, 5, 23, 23, $wellPale);
	glowlight(0, 6, 0, 16, 'a58cff');

	# ------------------------------------------------------------ claws
	# Four curved moonstone claws on the diagonals, rising from the middle
	# tier and bending in toward the star, gold-banded, crystal-tipped.
	fourfold(sub {
		my ($t) = @_;
		my @path = ([ -15, 4, -15 ], [ -19, 16, -19 ], [ -20, 28, -20 ], [ -17, 38, -17 ], [ -13, 45, -13 ]);
		my @pts = map { my ($x, $z) = $t->($_->[0], $_->[2]); [ $x + 0.5, $_->[1], $z + 0.5 ] } @path;
		chain(\@pts, [ 2.1, 1.9, 1.6, 1.2, 0.8 ], $moon);
		for my $i (1, 2, 3) {
			my $p = $pts[$i];
			cyl('y', $p->[0], $p->[2], 2.1 - $i * 0.3, $p->[1], $p->[1] + 1, $gold);
		}
		my ($tx, $tz) = $t->(-12, -12);
		ell($tx + 0.5, 48, $tz + 0.5, 1.3, 3, 1.3, $crystal);
		box($tx, 51, $tz, $tx, 52, $tz, $crystalPale);
	});

	# ------------------------------------------------------------ candle obelisks
	part('Flames', undef, [ 0, 0, 0 ]);
	hitbox('Flames', 'none');
	neon('Flames');
	use_part('Body');
	fourfold(sub {
		my ($t) = @_;
		my ($cx, $cz) = $t->(-1, -19);
		for my $dx (-1 .. 1) { for my $dz (-1 .. 1) { my ($x, $z) = $t->(-1 + $dx, -19 + $dz); box($x, 4, $z, $x, 12, $z, $moonDark) } }
		for my $dx (-2 .. 2) { for my $dz (-2 .. 2) { my ($x, $z) = $t->(-1 + $dx, -19 + $dz); box($x, 13, $z, $x, 13, $z, $gold) } }
		box($cx, 9, $cz, $cx, 10, $cz, $rune);
		box($cx, 14, $cz, $cx, 16, $cz, $wax);
		use_part('Flames');
		box($cx, 17, $cz, $cx, 17, $cz, $flame);
		use_part('Body');
		glowlight(($cx + 0.5) * 0.25, 4.5, ($cz + 0.5) * 0.25, 7, 'ffb860');
	});
	anchor('WishSpot', 0, 0, -4.5);

	# ------------------------------------------------------------ the star
	# Solid, not a cut-out: layers front to back, each a star scaled by how
	# near the middle it is, so the faces bevel up to a ridge. The big middle
	# layers are gold (the rim you see); the small outer ones its bright heart.
	part('Star', undef, [ -0.5, $SY, -0.5 ]);
	hitbox('Star', 'none');
	neon('Star');
	my $core = glow(starCore => 255, 236, 170);
	my $heart = glow(starHeart => 255, 250, 228);
	my $rim = solid(starRim => 236, 170, 58);
	my $rimDark = solid(starRimDark => 196, 132, 40);
	for my $z (-5 .. 4) {
		my $f = 1 - abs($z + 0.5) / 5.5;
		my $c = $f > 0.78 ? $rimDark : $f > 0.6 ? $rim : $f > 0.4 ? $core : $heart;
		prism('z', star_points(-0.5, $SY, 17 * $f + 2, 7 * $f + 1), $z, $z, $c);
	}
	glowlight(0, $SY * 0.25, 0, 26, 'ffd890');

	# ------------------------------------------------------------ rings
	# A level ring of gold dashes round the star with eight glints on it; the
	# client turns it about the star.
	part('Rings', undef, [ -0.5, $SY, -0.5 ]);
	hitbox('Rings', 'none');
	my $R = 25;
	my %done;
	for my $t (0 .. 719) {
		my $a = $t * 3.14159265 / 360;
		next if int($t / 30) % 2;
		my ($u, $v) = (floor_(-0.5 + $R * cos($a) + 0.5), floor_(-0.5 + $R * sin($a) + 0.5));
		box($u, $SY, $v, $u, $SY, $v, $gold) unless $done{"$u,$v"}++;
	}
	for my $i (0 .. 7) {
		my $a = ($i + 0.5) * 3.14159265 / 4;
		my ($u, $v) = (floor_(-0.5 + $R * cos($a) + 0.5), floor_(-0.5 + $R * sin($a) + 0.5));
		box($u, $SY - 1, $v, $u, $SY + 1, $v, $crystalPale);
		box($u - 1, $SY, $v, $u + 1, $SY, $v, $crystalPale);
		box($u, $SY, $v - 1, $u, $SY, $v + 1, $crystalPale);
	}

	# ------------------------------------------------------------ shards
	# Eight crystal shards circling between the well and the star.
	part('Shards', undef, [ -0.5, 36, -0.5 ]);
	hitbox('Shards', 'none');
	for my $i (0 .. 7) {
		my $a = $i * 3.14159265 / 4;
		my ($x, $z) = (floor_(-0.5 + 13 * cos($a) + 0.5), floor_(-0.5 + 13 * sin($a) + 0.5));
		my $y = 32 + ($i % 2) * 6;
		box($x, $y, $z, $x, $y + 6, $z, $crystal);
		box($x, $y + 1, $z + 1, $x, $y + 5, $z + 1, $crystalPale);
		box($x + 1, $y + 2, $z, $x + 1, $y + 4, $z, $crystal);
	}
});
1;
