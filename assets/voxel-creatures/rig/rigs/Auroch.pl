# Auroch: a great horned wild bull. Spine in two (the shoulder hump on the
# chest), heavy head, two-part legs, a two-joint tail hanging behind.
use RigKit;
mid(35);
bone('Hips', undef, [ 35, 30, 85 ], [ 35, 38, 92 ], 12, role => 'root: hips');
bone('Chest', 'Hips', [ 35, 32, 70 ], [ 35, 38, 48 ], 14, role => 'spine');
bone('Head', 'Chest', [ 35, 40, 28 ], [ 35, 45, 10 ], 10, within => [ undef, [ 25, 57 ], [ 0, 30 ] ], role => 'neck');
bone('Tail1', 'Hips', [ 35, 51, 97 ], [ 35, 36, 98 ], 2.5, within => [ [ 31, 39 ], [ 34, 53 ], [ 95, 99 ] ], role => 'tail');
bone('Tail2', 'Tail1', [ 35, 35, 98 ], [ 35, 16, 98 ], 2.5, within => [ [ 31, 39 ], [ 14, 34 ], [ 95, 99 ] ], role => 'tail');
sym('LeftFrontUpper', 'Chest', [ 27.5, 24, 46 ], [ 27.5, 12, 46 ], 3.5, within => [ [ 23, 32 ], [ 11, 28 ], [ 40, 53 ] ], role => 'shoulder');
sym('LeftFrontLower', 'LeftFrontUpper', [ 27.5, 11.5, 46 ], [ 27.5, 0, 46 ], 3.5, within => [ [ 23, 32 ], [ 0, 11 ], [ 40, 53 ] ], role => 'knee');
sym('LeftBackUpper', 'Hips', [ 27.5, 27, 90 ], [ 27.5, 13, 90 ], 3.5, within => [ [ 23, 32 ], [ 12, 31 ], [ 83, 95 ] ], role => 'hip');
sym('LeftBackLower', 'LeftBackUpper', [ 27.5, 12.5, 90.5 ], [ 27.5, 0, 90.5 ], 3.5, within => [ [ 23, 32 ], [ 0, 12 ], [ 83, 95 ] ], role => 'hock');
paint('Tail1', [ 34, 36 ], [ 30, 53 ], [ 95, 99 ]);
paint('Tail2', [ 34, 36 ], [ 14, 29 ], [ 95, 99 ]);
rig(name => 'Auroch', source => 'Auroch.vox', voxel => 0.065);
