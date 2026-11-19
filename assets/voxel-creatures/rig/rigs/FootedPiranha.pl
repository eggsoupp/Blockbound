# Footed piranha: a fish body on four pairs of thin legs, a lower jaw that
# chomps, a tail fin that wags.
use RigKit;
mid(33);
bone('Body', undef, [ 33, 16, 18 ], [ 33, 20, 22 ], 8, within => [ undef, [ 8, 30 ], undef ], role => 'root: body');
bone('Jaw', 'Body', [ 33, 13, 12 ], [ 33, 11, 1 ], 3, within => [ undef, [ 8, 14 ], [ 0, 11 ] ], role => 'jaw');
bone('Tail', 'Body', [ 33, 21, 29 ], [ 33, 22, 36 ], 5, within => [ undef, [ 11, 30 ], [ 29, 38 ] ], role => 'tail fin');
my $i = 0;
for my $z (6, 13, 20, 26) {
	$i++;
	sym("LeftLeg$i", 'Body', [ 25.5, 8, $z ], [ 25.5, 2, $z ], 2, within => [ [ 23, 28 ], [ 2, 8 ], [ $z - 2, $z + 2 ] ], role => 'leg');
}
rig(name => 'FootedPiranha', source => 'FootedPiranha.vox', voxel => 0.09);
