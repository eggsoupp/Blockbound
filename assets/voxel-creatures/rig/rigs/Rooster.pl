# Rooster: body, a neck and head that peck and bob, folded wings (each its
# own part, to flutter), a tail plume, thin bird legs.
use RigKit;
mid(34.5);
bone('Body', undef, [ 34.5, 14, 22 ], [ 34.5, 18, 15 ], 7, within => [ undef, [ 6, 31 ], [ 7, 33 ] ], role => 'root: body');
bone('Neck', 'Body', [ 34.5, 28, 15 ], [ 34.5, 33, 13 ], 5, within => [ undef, [ 28, 33 ], [ 7, 21 ] ], role => 'neck');
bone('Head', 'Neck', [ 34.5, 34, 13 ], [ 34.5, 39, 10 ], 4, within => [ undef, [ 34, 43 ], undef ], role => 'head');
bone('Tail', 'Body', [ 34.5, 24, 31 ], [ 34.5, 24, 42 ], 6, within => [ undef, [ 12, 31 ], [ 31, 45 ] ], role => 'tail');
sym('LeftWing', 'Body', [ 28.5, 24, 16 ], [ 28.5, 15, 24 ], 3, within => [ [ 27, 29 ], [ 10, 28 ], [ 9, 28 ] ], role => 'wing');
sym('LeftThigh', 'Body', [ 31, 9, 22 ], [ 31, 5, 22 ], 2.5, within => [ [ 29, 33 ], [ 5, 10 ], [ 16, 27 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 31, 5, 22 ], [ 31, 1, 22 ], 2.5, within => [ [ 28, 34 ], [ 0, 4 ], [ 14, 28 ] ], role => 'ankle');
rig(name => 'Rooster', source => 'Rooster.vox', voxel => 0.09);
