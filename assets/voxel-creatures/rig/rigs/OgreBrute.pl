# Ogre brute: hulking biped holding two double axes hanging in front.
# Upper arms at the sides, forearms forward to the hands, each axe its own
# part on the hand (RightAxe is thrown by Creatures.OgreBrute). The two
# axes overlap in X and are told apart by depth (left Z 24-25, right 22-23).
use RigKit;
mid(24.5);
bone('Hips', undef, [ 24.5, 40, 38 ], [ 24.5, 34, 38 ], 10, within => [ undef, [ 26, 46 ], [ 26, 47 ] ], role => 'root: pelvis');
bone('Chest', 'Hips', [ 24.5, 46, 38 ], [ 24.5, 62, 38 ], 12, within => [ [ 9, 40 ], [ 44, 70 ], [ 26, 47 ] ], role => 'spine');
bone('Head', 'Chest', [ 24.5, 69, 37 ], [ 24.5, 76, 33 ], 6, within => [ [ 17, 32 ], [ 69, 82 ], undef ], role => 'neck');
bone('LeftUpperArm', 'Chest', [ 8, 64, 35 ], [ 5, 52, 33 ], 6, within => [ [ 0, 12 ], [ 46, 70 ], [ 26, 47 ] ], role => 'shoulder');
bone('LeftForearm', 'LeftUpperArm', [ 6, 51, 32 ], [ 14, 51, 25 ], 4, within => [ [ 4, 19 ], [ 44, 57 ], [ 21, 33 ] ], role => 'elbow');
bone('LeftAxe', 'LeftForearm', [ 15, 51, 24.5 ], [ 15, 15, 24.5 ], 2, within => [ undef, [ 9, 62 ], [ 24, 25 ] ], role => 'weapon', keep_pieces => 1);
bone('RightUpperArm', 'Chest', [ 41, 64, 35 ], [ 44, 52, 33 ], 6, within => [ [ 37, 49 ], [ 46, 70 ], [ 26, 47 ] ], role => 'shoulder');
bone('RightForearm', 'RightUpperArm', [ 43, 51, 32 ], [ 34, 48, 24 ], 4, within => [ [ 29, 45 ], [ 42, 56 ], [ 21, 33 ] ], role => 'elbow');
bone('RightAxe', 'RightForearm', [ 30.5, 48, 22.5 ], [ 30.5, 15, 22.5 ], 2, within => [ undef, [ 9, 62 ], [ 22, 23 ] ], role => 'weapon (thrown)', keep_pieces => 1);
sym('LeftThigh', 'Hips', [ 16, 30, 38 ], [ 15, 16, 38 ], 5, within => [ [ 9, 22 ], [ 11, 34 ], [ 29, 47 ] ], role => 'hip');
sym('LeftShin', 'LeftThigh', [ 15, 15, 38 ], [ 13, 9, 37 ], 5, within => [ [ 7, 22 ], [ 9, 15 ], [ 26, 47 ] ], role => 'knee');
sym('LeftFoot', 'LeftShin', [ 12.5, 8.5, 39 ], [ 12, 2, 32 ], 5, within => [ [ 7, 22 ], [ 0, 8 ], [ 26, 47 ] ], role => 'ankle');
paint('LeftAxe', undef, [ 9, 43 ], [ 24, 25 ]);
paint('RightAxe', undef, [ 9, 41 ], [ 22, 23 ]);
rig(name => 'OgreBrute', source => 'OgreBrute.vox', voxel => 0.09);
