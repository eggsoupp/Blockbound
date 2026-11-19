# Beisa oryx: a long-horned antelope. Spine in two, head and neck with the
# horns, slim two-part legs (front knee folds back, hind hock points back).
use RigKit;
mid(34.5);
bone('Hips', undef, [ 34.5, 26, 40 ], [ 34.5, 30, 46 ], 7, role => 'root: hips');
bone('Chest', 'Hips', [ 34.5, 28, 32 ], [ 34.5, 30, 20 ], 8, role => 'spine');
bone('Head', 'Chest', [ 34.5, 31, 16 ], [ 34.5, 38, 5 ], 6, within => [ undef, [ 30, 54 ], [ 0, 17 ] ], role => 'neck');
sym('LeftFrontUpper', 'Chest', [ 31, 21, 20 ], [ 31, 14, 20 ], 2.5, within => [ [ 29, 33 ], [ 14, 24 ], [ 15, 24 ] ], role => 'shoulder');
sym('LeftFrontLower', 'LeftFrontUpper', [ 31, 14, 20 ], [ 31, 0, 19 ], 2.5, within => [ [ 29, 33 ], [ 0, 13 ], [ 15, 24 ] ], role => 'knee');
sym('LeftBackUpper', 'Hips', [ 31, 27, 44 ], [ 31, 17, 46 ], 3, within => [ [ 29, 33 ], [ 16, 30 ], [ 38, 48 ] ], role => 'hip');
sym('LeftBackLower', 'LeftBackUpper', [ 31, 17, 46.5 ], [ 31, 0, 47 ], 2.5, within => [ [ 29, 33 ], [ 0, 16 ], [ 40, 48 ] ], role => 'hock');
rig(name => 'BeisaOryx', source => 'BeisaOryx.vox', voxel => 0.07);
