# Chests. One builder, six chests:
#   storage (islands): BasicChest, RareChest, LegendaryChest, each also
#     written open (<Id>Open) for ChestServer to swap in.
#   world loot (Landmarks/ChestModels): Cache, Stash, Hoard. Their lid swings
#     in game about the Hinge; parts named Accent / LidAccent are recoloured
#     with the biome's colour, so one model serves every biome.
#
# Frame: x -a..a-1 (mirror across x = -0.5), feet at y 0, body y 1..h, lid
# from y h+1, back face z = zb, front z = zf. The hinge line is the body's
# back top edge: y = h+1, z = zb (voxel edges).
use strict; use warnings;
use VoxLib; use DecorKit;

sub chest {
	my (%o) = @_;
	my ($a, $h, $L, $zb, $zf) = @o{qw(a h lid zb zf)};
	my ($wood, $frame, $metal) = map { ref $_ ? $_ : tex($_) } @o{qw(wood frame metal)};
	my $dome = $o{dome};
	my $inside = $o{lining} ? tex($o{lining}) : tex('oak_plank', 0.45);

	# The lid's cross-section (z, y): a flat slab, or a barrel vault whose
	# sides drop straight for a voxel before they round over.
	my $zc = ($zb + $zf) / 2;
	my $rz = ($zf - $zb + 1) / 2;
	my $lidAt = sub {
		my ($z, $y) = @_;
		my $t = $y - $h;			# 1..L
		return 0 if $t < 1 || $t > $L || $z < $zb || $z > $zf;
		return 1 unless $dome;
		return 1 if $t == 1;
		my $dz = ($z - $zc) / $rz;
		my $dy = ($t - 0.5) / ($L + 0.35);
		return $dz * $dz + $dy * $dy <= 1.02;
	};
	# Feet: a metal cap under each corner.
	for my $z ($zb, $zf - 1) {
		box(-$a, 0, $z, -$a + 1, 0, $z + 1, $metal);
		box($a - 2, 0, $z, $a - 1, 0, $z + 1, $metal);
	}
	# Body, hollowed, walls one voxel (two with a lining).
	box(-$a, 1, $zb, $a - 1, $h, $zf, $wood);
	my $w = $o{lining} ? 2 : 1;
	cutting(sub { box(-$a + $w, 1 + $w, $zb + $w, $a - 1 - $w, $h, $zf - $w, 'x') });
	box(-$a + $w, 1 + $w, $zb + $w, $a - 1 - $w, 1 + $w, $zf - $w, $inside);
	if ($o{lining}) {
		painting(sub {
			box(-$a + 1, 2, $zb + 1, $a - 2, $h, $zb + 1, $inside); box(-$a + 1, 2, $zf - 1, $a - 2, $h, $zf - 1, $inside);
			box(-$a + 1, 2, $zb + 1, -$a + 1, $h, $zf - 1, $inside); box($a - 2, 2, $zb + 1, $a - 2, $h, $zf - 1, $inside);
		});
	}
	# Frame: corner posts, a bottom rim and a top rim.
	painting(sub {
		for my $x (-$a, $a - 1) { for my $z ($zb, $zf) { box($x, 1, $z, $x, $h, $z, $frame) } }
		for my $y (1, $h) {
			box(-$a, $y, $zb, $a - 1, $y, $zb, $frame); box(-$a, $y, $zf, $a - 1, $y, $zf, $frame);
			box(-$a, $y, $zb, -$a, $y, $zf, $frame); box($a - 1, $y, $zb, $a - 1, $y, $zf, $frame);
		}
	});
	$o{inside}->() if $o{inside};

	# The lid.
	part('Lid', 'Body', [ 0, 0, 0 ], 'Lid');
	for my $z ($zb .. $zf) {
		for my $y ($h + 1 .. $h + $L) {
			box(-$a, $y, $z, $a - 1, $y, $z, $wood) if $lidAt->($z, $y);
		}
	}
	painting(sub {
		# End caps: the lid's two side faces in frame wood, rim along the bottom.
		for my $z ($zb .. $zf) { for my $y ($h + 1 .. $h + $L) {
			next unless $lidAt->($z, $y);
			my $edge = !$lidAt->($z, $y + 1) || !$lidAt->($z - 1, $y) || !$lidAt->($z + 1, $y);
			if ($edge) { box(-$a, $y, $z, -$a, $y, $z, $frame); box($a - 1, $y, $z, $a - 1, $y, $z, $frame) }
		} }
		box(-$a, $h + 1, $zb, $a - 1, $h + 1, $zf, $frame);
		box(-$a + 1, $h + 1, $zb + 1, $a - 2, $h + 1, $zf - 1, $o{lidInside} ? tex($o{lidInside}) : $inside);
	});

	# Bands: metal straps standing a voxel proud over the front, the top and
	# the back, on the body and over the lid.
	# Over the lid the strap is the outline of its cross-section: every cell
	# just outside it, from the front face over the top to the back edge,
	# with the steps of a vault filled so it reads as one strap.
	my @strap;
	for my $z ($zb .. $zf + 1) {
		for my $y ($h + 1 .. $h + $L + 1) {
			next if $lidAt->($z, $y);
			push @strap, [ $z, $y ] if $lidAt->($z, $y - 1) || $lidAt->($z - 1, $y) || ($z > $zb && $lidAt->($z + 1, $y));
		}
	}
	# A vaulted lid's steps would turn a standing strap into a zigzag, so
	# there the straps are inlaid flush, body and lid alike.
	my @bands = @{ $o{bands} };
	for my $bx (map { ($_, -1 - $_) } @bands) {
		use_part('Body');
		if ($dome) {
			painting(sub { box($bx, 1, $zf, $bx, $h, $zf, $metal); box($bx, 1, $zb, $bx, $h, $zb, $metal) });
			use_part('Lid');
			painting(sub { box($bx, $h + 1, $zb, $bx, $h + $L, $zf, $metal) });
			next;
		}
		box($bx, 1, $zf + 1, $bx, $h, $zf + 1, $metal);
		box($bx, 1, $zb - 1, $bx, $h, $zb - 1, $metal);
		use_part('Lid');
		box($bx, $_->[1], $_->[0], $bx, $_->[1], $_->[0], $metal) for @strap;
	}

	# Corner guards: an L of metal round each corner, top and bottom of the
	# body (and the lid's top corners when it is flat).
	if (my $g = $o{guards}) {
		$g = tex($g) unless ref $g;
		my @ranges = ([ 'Body', 1, 2 ], [ 'Body', $h - 1, $h ]);
		push @ranges, [ 'Lid', $h + $L - 1, $h + $L ] unless $dome;
		for my $r (@ranges) {
			use_part($r->[0]);
			for my $x (-$a, $a - 1) {
				my $dx = $x < 0 ? 1 : -1;
				for my $z ($zb, $zf) {
					my $dz = $z == $zb ? 1 : -1;
					box($x, $r->[1], $z, $x + $dx, $r->[2], $z, $g);
					box($x, $r->[1], $z, $x, $r->[2], $z + $dz, $g);
				}
			}
		}
	}

	# The lock: a plate on the body, a hasp on the lid over it.
	use_part('Body');
	my $lock = ref $o{lock} ? $o{lock} : tex($o{lock});
	box(-2, $h - 3, $zf + 1, 1, $h, $zf + 1, $lock);
	box(-1, $h - 2, $zf + 1, 0, $h - 2, $zf + 1, solid(keyhole => 26, 22, 24)) unless $o{accent};
	use_part('Lid');
	box(-1, $h + 1, $zf + 1, 0, $h + 2, $zf + 1, $lock);
	box(-1, $h, $zf + 1, 0, $h, $zf + 1, $lock);
	if ($o{accent}) {
		# Biome colour: a gem set in the lock plate and a stripe round the lid.
		my $acc = solid(accent => 120, 200, 210);
		part('Accent', 'Body', [ 0, 0, 0 ], 'Accent');
		box(-1, $h - 2, $zf + 2, 0, $h - 1, $zf + 2, $acc);
		part('LidAccent', 'Body', [ 0, 0, 0 ], 'Accent');
		for my $z ($zb + 1 .. $zf - 1) {
			box(-$a - 0, $h + 2, $z, -$a, $h + 2, $z, $acc) if $o{stripeSides};
			box($a - 1, $h + 2, $z, $a - 1, $h + 2, $z, $acc) if $o{stripeSides};
		}
		my $ys = $h + 2;
		for my $x (-$a + 1 .. $a - 2) {
			next if grep { $x == $_ || $x == -1 - $_ } @bands, -1, 0;
			box($x, $ys, $zf, $x, $ys, $zf, $acc) if $lidAt->($zf, $ys);
		}
	}
	use_part('Body');
	hinge(0, ($h + 1) * 0.25, $zb * 0.25);
}

# ---------------------------------------------------------------- storage

# Wide enough that fitWidth (3.4 studs) barely rescales them; the open lid
# stands up behind and stays inside the cell.
piece('BasicChest', sub {
	main::opens('BasicChest', 9, -4);
	chest(a => 7, h => 8, lid => 3, zb => -4, zf => 5,
		wood => 'oak_plank', frame => tex('oak_plank', 0.62), metal => 'iron_dark', lock => 'iron',
		bands => [ -5 ]);
});

piece('RareChest', sub {
	main::opens('RareChest', 9, -4);
	chest(a => 7, h => 8, lid => 3, zb => -4, zf => 5,
		wood => 'blackwood', frame => tex('blackwood', 0.75), metal => 'steel', lock => 'silver',
		bands => [ -4 ], guards => 'silver');
});

piece('LegendaryChest', sub {
	main::opens('LegendaryChest', 9, -3);
	chest(a => 7, h => 8, lid => 4, zb => -3, zf => 4, dome => 1,
		wood => 'mythwood', frame => tex('mythwood', 0.7), metal => 'gold', lock => 'gold',
		lining => 'velvet', lidInside => 'velvet', bands => [ -6, -3 ], guards => 'gold');
	# An amethyst on each side's middle.
	box(-8, 4, -1, -8, 5, 0, tex('amethyst', 0.8));
	box(7, 4, -1, 7, 5, 0, tex('amethyst', 0.8));
});

# ---------------------------------------------------------------- world loot

piece('Cache', sub {
	main::hinged('Cache', 7, -4);
	chest(a => 6, h => 6, lid => 2, zb => -4, zf => 3,
		wood => 'weathered', frame => tex('weathered', 0.7), metal => 'iron_dark', lock => 'iron',
		bands => [ -5 ], accent => 1,
		inside => sub {
			# A bed of straw with a couple of things on it.
			box(-4, 3, -2, 3, 3, 1, tex('straw'));
			box(-3, 4, -1, -2, 4, 0, tex('gold'));
			box(1, 4, -1, 2, 4, 0, tex('gold'));
		});
});

piece('Stash', sub {
	main::hinged('Stash', 8, -5);
	chest(a => 7, h => 7, lid => 3, zb => -5, zf => 4, dome => 1,
		wood => tex('oak_plank', 0.6), frame => tex('oak_plank', 0.42), metal => 'brass', lock => 'gold',
		bands => [ -6, -3 ], accent => 1,
		inside => sub {
			ell(-0.5, 2.5, -0.5, 4.8, 2.2, 3.2, tex('gold'));
			box(-1, 4, -2, 0, 4, -1, tex('gold', 1.2));
		});
});

piece('Hoard', sub {
	main::hinged('Hoard', 9, -5);
	chest(a => 8, h => 8, lid => 4, zb => -5, zf => 4, dome => 1,
		wood => 'royalwood', frame => tex('royalwood', 0.65), metal => 'gold', lock => 'gold',
		lining => 'crimson_velvet', lidInside => 'crimson_velvet', bands => [ -7, -4 ], accent => 1, stripeSides => 1, guards => 'gold',
		inside => sub {
			# Heaped coin, above the rim, with a goblet and gems in it.
			ell(-0.5, 4, -0.5, 5.6, 4.4, 3.0, tex('gold'));
			box(-1, 8, -1, 0, 8, 0, tex('gold', 1.2));
			box(-4, 6, 0, -4, 6, 0, solid(ruby => 210, 40, 70));
			box(3, 6, 0, 3, 6, 0, solid(ruby => 210, 40, 70));
			box(-2, 7, -2, -2, 7, -2, solid(emerald => 50, 190, 110));
			box(1, 7, -2, 1, 7, -2, solid(emerald => 50, 190, 110));
		});
});

1;
