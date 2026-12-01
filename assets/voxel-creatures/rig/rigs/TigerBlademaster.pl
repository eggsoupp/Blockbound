# Tiger blademaster: caped tiger standing with arms crossed, a sabre in each
# hand pointing down and crossed below. Each forearm carries the sword in
# its hand (the left hand holds the right-hand sword, the arms being
# crossed), so the X can open into a double slash. The cape hangs in two
# parts behind and sways.
use RigKit;
mid(49.5);
bone('Hips', undef, [ 49.5, 36, 14 ], [ 49.5, 40, 14 ], 8, within => [ [ 37, 62 ], [ 30, 44 ], [ 0, 22 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 49.5, 44, 14 ], [ 49.5, 64, 14 ], 9, within => [ undef, [ 42, 72 ], [ 0, 23 ] ], role => 'spine');
bone('Head', 'Chest', [ 49.5, 71, 14 ], [ 49.5, 78, 8 ], 7, within => [ undef, [ 70, 86 ], undef ], role => 'neck');
sym('LeftUpperArm', 'Chest', [ 35, 67, 12 ], [ 35, 60, 9 ], 3.5, within => [ [ 31, 39 ], [ 56, 70 ], [ 3, 20 ] ], role => 'shoulder');
bone('LeftForearm', 'LeftUpperArm', [ 35, 59, 7 ], [ 56, 61, 3 ], 3.5, within => [ undef, [ 54, 64 ], [ 0, 10 ] ], role => 'elbow (crossed)');
bone('RightForearm', 'RightUpperArm', [ 64, 59, 7 ], [ 41, 62, 3 ], 3.5, within => [ undef, [ 54, 64 ], [ 0, 10 ] ], role => 'elbow (crossed)');
bone('LeftSword', 'LeftForearm', [ 55, 61, 3 ], [ 50, 20, 3 ], 2.5, within => [ [ 44, 62 ], [ 18, 62 ], [ 0, 6 ] ], role => 'weapon', keep_pieces => 1);
bone('RightSword', 'RightForearm', [ 41, 62, 3 ], [ 49, 20, 3 ], 2.5, within => [ [ 36, 54 ], [ 18, 68 ], [ 0, 6 ] ], role => 'weapon', keep_pieces => 1);
bone('Cape1', 'Chest', [ 49.5, 68, 22 ], [ 49.5, 46, 27 ], 12, within => [ undef, [ 44, 74 ], [ 14, 31 ] ], role => 'cape');
bone('Cape2', 'Cape1', [ 49.5, 45, 27 ], [ 49.5, 16, 28 ], 12, within => [ undef, [ 12, 44 ], [ 14, 31 ] ], role => 'cape');
sym('LeftThigh', 'Hips', [ 42.5, 34, 14 ], [ 42.5, 22, 14 ], 4.5, within => [ [ 36, 48 ], [ 17, 36 ], [ 5, 22 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 42.5, 21, 14 ], [ 42.5, 11, 14 ], 4.5, within => [ [ 36, 49 ], [ 10, 21 ], [ 5, 22 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 42.5, 10, 14 ], [ 42.5, 2, 10 ], 4.5, within => [ [ 35, 50 ], [ 0, 10 ], undef ], role => 'ankle');
# The cape is its own colours wherever they are, sides included.
paint('Cape1', undef, [ 44, 74 ], [ 12, 31 ], 164);
paint('Cape2', undef, [ 12, 43 ], [ 12, 31 ], 164);
paint('Cape1', undef, [ 44, 74 ], [ 12, 31 ], 99);
paint('Cape2', undef, [ 12, 43 ], [ 12, 31 ], 99);
paint('LeftSword', [ 50, 60 ], [ 20, 53 ], [ 0, 6 ]);
paint('RightSword', [ 37, 46 ], [ 20, 57 ], [ 0, 6 ]);
rig(name => 'TigerBlademaster', source => 'TigerBlademaster.vox', voxel => 0.065);
