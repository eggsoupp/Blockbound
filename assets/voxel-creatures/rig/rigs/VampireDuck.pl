# Vampire duck: a long-billed duck with fangs. Body, head, a lower bill
# that opens, tail, short legs on big webbed feet.
use RigKit;
mid(46);
bone('Body', undef, [ 45.5, 12, 36 ], [ 45.5, 14, 28 ], 8, within => [ undef, [ 5, 21 ], [ 22, 48 ] ], role => 'root: body');
bone('Head', 'Body', [ 45.5, 20, 24 ], [ 45.5, 24, 15 ], 6, within => [ undef, [ 19, 28 ], [ 0, 26 ] ], role => 'neck');
bone('Jaw', 'Head', [ 45.5, 21, 13 ], [ 45.5, 19, 2 ], 3, within => [ undef, [ 15, 21 ], [ 0, 14 ] ], role => 'lower bill');
bone('Tail', 'Body', [ 45.5, 18, 44 ], [ 45.5, 19, 48 ], 3, within => [ undef, [ 15, 22 ], [ 44, 48 ] ], role => 'tail');
sym('LeftLeg', 'Body', [ 40.5, 6, 37 ], [ 40.5, 2, 37 ], 2, within => [ [ 38, 43 ], [ 2, 6 ], [ 33, 41 ] ], role => 'hip');
sym('LeftFoot', 'LeftLeg', [ 40.5, 2, 37 ], [ 40.5, 0, 28 ], 2.5, within => [ [ 34, 45 ], [ 0, 1 ], [ 22, 41 ] ], role => 'ankle');
rig(name => 'VampireDuck', source => 'VampireDuck.vox', voxel => 0.09);
