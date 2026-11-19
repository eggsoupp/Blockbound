# Cobra: coiled on the ground in a loop, the neck rising in an S to the
# flared hood and head. The ground coil is a root and three tail parts (a
# slither wave runs down them); the neck is two parts, the hood on the
# upper one, then the head.
use RigKit;
mid(42.5);
bone('Coil', undef, [ 40, 3, 12 ], [ 34, 3, 27 ], 4, within => [ undef, [ 0, 6 ], [ 6, 28 ] ], role => 'root: coil');
bone('Tail1', 'Coil', [ 34, 3, 28 ], [ 40, 3, 39 ], 4, within => [ [ 30, 44 ], [ 0, 6 ], [ 28, 42 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 41, 3, 39 ], [ 58, 3, 35 ], 4, within => [ [ 42, 63 ], [ 0, 6 ], [ 28, 42 ] ], role => 'tail');
bone('Tail3', 'Tail2', [ 58, 3, 38 ], [ 47, 3, 58 ], 4, within => [ [ 44, 63 ], [ 0, 6 ], [ 40, 59 ] ], role => 'tail');
bone('Neck1', 'Coil', [ 42.5, 5, 4 ], [ 42.5, 27, 13 ], 4, within => [ undef, [ 5, 28 ], [ 0, 18 ] ], role => 'neck');
bone('Neck2', 'Neck1', [ 42.5, 28, 14 ], [ 42.5, 43, 15 ], 7, within => [ undef, [ 29, 43 ], undef ], role => 'hood');
bone('Head', 'Neck2', [ 42.5, 44, 14 ], [ 42.5, 46, 2 ], 4, within => [ undef, [ 44, 47 ], undef ], role => 'head');
rig(name => 'Cobra', source => 'Cobra.vox', voxel => 0.085);
