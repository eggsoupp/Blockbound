# Evil rat: low body in two halves so the spine flexes as it scurries,
# a head, stubby legs splayed at the sides, a four-joint tail.
use RigKit;
mid(42.5);
bone('Hips', undef, [ 42.5, 11, 34 ], [ 42.5, 13, 44 ], 7, role => 'root: haunches');
bone('Chest', 'Hips', [ 42.5, 11, 32 ], [ 42.5, 13, 22 ], 7, role => 'spine: shoulders');
bone('Head', 'Chest', [ 42.5, 10, 17 ], [ 42.5, 9, 5 ], 5, within => [ undef, undef, [ 0, 17 ] ], role => 'neck');
my @tz = ([ 47, 54 ], [ 55, 61 ], [ 62, 68 ], [ 69, 76 ]);
my $parent = 'Hips';
for my $i (0 .. 3) {
	my ($a, $b) = @{ $tz[$i] };
	bone('Tail' . ($i + 1), $parent, [ 42.5, 13, $a - 0.5 ], [ 42.5, 13, $b ], 2.5, within => [ undef, [ 8, 17 ], [ $a - ($i ? 0 : 3), $b ] ], role => 'tail');
	$parent = 'Tail' . ($i + 1);
}
sym('LeftFrontLeg', 'Chest', [ 35.5, 6, 21 ], [ 35, 0, 21 ], 3, within => [ [ 33, 38 ], [ 0, 7 ], [ 14, 27 ] ], role => 'leg');
sym('LeftBackLeg', 'Hips', [ 35, 6, 45 ], [ 34.5, 0, 45.5 ], 3, within => [ [ 33, 39 ], [ 0, 7 ], [ 40, 50 ] ], role => 'leg');
rig(name => 'EvilRat', source => 'EvilRat.vox', voxel => 0.07);
