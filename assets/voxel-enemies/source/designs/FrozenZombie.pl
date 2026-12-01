# Frozen Zombie: the Zombie (ZombieKit) dead in the snow: frost-blue skin,
# a rime-white shirt, ice-blue eyes. Same mesh as the Zombie, own palette.
use strict; use warnings;
use VoxLib;
use ZombieKit;

model('FrozenZombie', voxel => 0.1, unit => 2, desc => 'Frost-blue zombie in rimed rags with ice-blue eyes');
ZombieKit::colours(
	skin => [ 150, 182, 204 ], skinDark => [ 112, 142, 170 ], wound => [ 70, 92, 140 ],
	shirt => [ 214, 226, 236 ], shirtDark => [ 168, 186, 204 ], trousers => [ 84, 92, 112 ], trousersDark => [ 62, 68, 86 ],
	hair => [ 226, 236, 244 ], eye => [ 120, 220, 255 ], socket => [ 36, 44, 60 ], tooth => [ 230, 236, 240 ],
	shoe => [ 54, 58, 70 ], rib => [ 228, 236, 242 ], belt => [ 120, 130, 150 ],
);
ZombieKit::body();
finish();
