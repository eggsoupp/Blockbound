# Husk: the Zombie (ZombieKit) dried out in the desert: leathery tan skin,
# sun-bleached rags, amber eyes. Same mesh as the Zombie, own palette.
use strict; use warnings;
use VoxLib;
use ZombieKit;

model('Husk', voxel => 0.1, unit => 2, desc => 'Sun-dried desert zombie in bleached rags with amber eyes');
ZombieKit::colours(
	skin => [ 176, 146, 102 ], skinDark => [ 138, 110, 74 ], wound => [ 112, 58, 40 ],
	shirt => [ 214, 196, 156 ], shirtDark => [ 172, 152, 112 ], trousers => [ 140, 108, 72 ], trousersDark => [ 108, 82, 54 ],
	hair => [ 92, 70, 48 ], eye => [ 255, 190, 70 ], socket => [ 52, 36, 26 ], tooth => [ 226, 210, 170 ],
	shoe => [ 92, 66, 44 ], rib => [ 226, 212, 176 ], belt => [ 112, 84, 54 ],
);
ZombieKit::body();
finish();
