# Gorilla: a knuckle-walker. Long arms plant on the knuckles in front, short
# legs push from behind, the chest hunches over both.
# Body centre X = 35.5 (left side is low X; right = 71 - left).
my @L = (
	# name, parent, pivot, to, r, within
	[ 'LeftUpperArm', 'Chest', [ 29, 31, 10 ], [ 29, 18, 9.5 ], 4.5, [ [ 23, 34 ], [ 16, 36 ], [ 3, 16 ] ] ],
	[ 'LeftForearm', 'LeftUpperArm', [ 29, 17, 9.5 ], [ 29, 6, 9.5 ], 4.5, [ [ 23, 34 ], [ 5, 18 ], [ 3, 16 ] ] ],
	[ 'LeftHand', 'LeftForearm', [ 29, 5, 9.5 ], [ 29, 1, 9.5 ], 4.5, [ [ 23, 34 ], [ 0, 6 ], [ 3, 16 ] ] ],
	[ 'LeftThigh', 'Hips', [ 30, 19, 37 ], [ 30, 10, 37 ], 4.5, [ [ 25, 35 ], [ 9, 22 ], [ 29, 44 ] ] ],
	[ 'LeftShin', 'LeftThigh', [ 30, 9.5, 37 ], [ 30, 1, 37 ], 4.5, [ [ 25, 35 ], [ 0, 10 ], [ 29, 44 ] ] ],
);
my @bones = (
	{ name => 'Hips', pivot => [ 35.5, 21, 34 ], to => [ 35.5, 26, 32 ], r => 7, role => 'root: pelvis' },
	{ name => 'Chest', parent => 'Hips', pivot => [ 35.5, 25, 26 ], to => [ 35.5, 29, 14 ], r => 8, role => 'spine: hunched chest and shoulders' },
	{ name => 'Head', parent => 'Chest', pivot => [ 35.5, 35, 11 ], to => [ 35.5, 39, 5 ], r => 5, role => 'neck', within => [ [ 29, 42 ], [ 33, 45 ], [ 0, 18 ] ] },
);
for my $l (@L) {
	my ($n, $p, $piv, $to, $r, $w) = @$l;
	push @bones, { name => $n, parent => $p, pivot => $piv, to => $to, r => $r, within => $w, role => 'limb' };
	(my $rn = $n) =~ s/Left/Right/; (my $rp = $p) =~ s/Left/Right/;
	push @bones, { name => $rn, parent => $rp, pivot => [ 71 - $piv->[0], @$piv[ 1, 2 ] ], to => [ 71 - $to->[0], @$to[ 1, 2 ] ], r => $r,
		within => [ [ 71 - $w->[0][1], 71 - $w->[0][0] ], $w->[1], $w->[2] ], role => 'limb' };
}
{
	name => 'Gorilla', source => 'Gorilla.vox', voxel => 0.14,
	desc => 'Knuckle-walking gorilla',
	bones => \@bones,
}
