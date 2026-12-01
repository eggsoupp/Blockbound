# Longleg: a gaunt hunched thing on four very long legs, its head hanging
# low and forward on a long neck, the jaw hanging open.
use RigKit;
mid(41);
bone('Hips', undef, [ 41, 62, 80 ], [ 41, 75, 75 ], 10, within => [ undef, [ 50, 98 ], [ 62, 99 ] ], role => 'root: haunches');
bone('Chest', 'Hips', [ 41, 70, 62 ], [ 41, 80, 50 ], 12, within => [ undef, [ 55, 98 ], [ 38, 66 ] ], role => 'spine');
bone('Neck', 'Chest', [ 41, 58, 44 ], [ 41, 50, 28 ], 6, within => [ [ 28, 54 ], [ 38, 62 ], [ 18, 47 ] ], role => 'neck');
bone('Head', 'Neck', [ 41, 50, 22 ], [ 41, 47, 6 ], 7, within => [ [ 28, 54 ], [ 38, 58 ], [ 0, 22 ] ], role => 'head');
bone('Jaw', 'Head', [ 41, 45, 16 ], [ 41, 42, 4 ], 3, within => [ [ 30, 52 ], [ 39, 45 ], [ 0, 16 ] ], role => 'jaw');
bone('Tail', 'Hips', [ 41, 54, 88 ], [ 41, 47, 97 ], 2.5, within => [ [ 36, 46 ], [ 44, 56 ], [ 87, 99 ] ], role => 'tail');
sym('LeftFrontUpper', 'Chest', [ 28.5, 62, 50 ], [ 28.5, 32, 47 ], 4.5, within => [ [ 22, 35 ], [ 30, 64 ], [ 36, 58 ] ], role => 'shoulder');
sym('LeftFrontLower', 'LeftFrontUpper', [ 28.5, 31, 47 ], [ 28.5, 1, 42 ], 4, within => [ [ 22, 35 ], [ 0, 30 ], [ 34, 58 ] ], role => 'knee');
sym('LeftBackUpper', 'Hips', [ 29, 62, 79 ], [ 29, 32, 83 ], 4.5, within => [ [ 22, 35 ], [ 30, 64 ], [ 70, 99 ] ], role => 'hip');
sym('LeftBackLower', 'LeftBackUpper', [ 29, 31, 83 ], [ 29, 1, 92 ], 4, within => [ [ 22, 35 ], [ 0, 30 ], [ 75, 99 ] ], role => 'hock');
paint('Jaw', [ 30, 52 ], [ 39, 43 ], [ 0, 14 ]);
rig(name => 'Longleg', source => 'Longleg.vox', voxel => 0.075);
