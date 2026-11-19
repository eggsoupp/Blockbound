# Beagle: a small hound. Spine in two, head with ears, an up-curled tail,
# four two-part legs.
use RigKit;
mid(34.5);
bone('Hips', undef, [ 34.5, 14, 30 ], [ 34.5, 17, 36 ], 6, role => 'root: hips');
bone('Chest', 'Hips', [ 34.5, 15, 24 ], [ 34.5, 17, 14 ], 6, role => 'spine');
bone('Head', 'Chest', [ 34.5, 21, 13 ], [ 34.5, 26, 5 ], 6, within => [ undef, [ 18, 31 ], [ 0, 17 ] ], role => 'neck');
bone('Tail', 'Hips', [ 34.5, 23, 37 ], [ 34.5, 29, 42 ], 2.5, within => [ undef, [ 22, 31 ], [ 36, 43 ] ], role => 'tail');
sym('LeftFrontUpper', 'Chest', [ 30, 12, 13 ], [ 30, 5, 12.5 ], 2, within => [ [ 28, 32 ], [ 5, 13 ], [ 7, 19 ] ], role => 'shoulder');
sym('LeftFrontLower', 'LeftFrontUpper', [ 30, 5, 12.5 ], [ 30, 0, 11.5 ], 2, within => [ [ 28, 32 ], [ 0, 4 ], [ 7, 19 ] ], role => 'wrist');
sym('LeftBackUpper', 'Hips', [ 30, 12, 33 ], [ 30, 5, 34 ], 2.5, within => [ [ 28, 32 ], [ 5, 13 ], [ 28, 39 ] ], role => 'hip');
sym('LeftBackLower', 'LeftBackUpper', [ 30, 5, 34 ], [ 30, 0, 33 ], 2, within => [ [ 28, 32 ], [ 0, 4 ], [ 28, 39 ] ], role => 'hock');
rig(name => 'Beagle', source => 'Beagle.vox', voxel => 0.075);
