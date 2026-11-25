# Zombie: the restless dead of the Plains at night. A shambling corpse in a
# torn shirt and ripped trousers, grey-green skin, ribs through a rip, a
# slack jaw (its own part), dark sockets with pale glowing eyes, lank hair,
# one shoe. The body is ZombieKit; FrozenZombie and Husk recolour it.
use strict; use warnings;
use VoxLib;
use ZombieKit;

model('Zombie', voxel => 0.1, unit => 2, desc => 'Shambling zombie in a torn shirt with a slack jaw and pale glowing eyes');
ZombieKit::colours(
	skin => [ 122, 148, 106 ], skinDark => [ 92, 116, 80 ], wound => [ 120, 46, 40 ],
	shirt => [ 86, 112, 140 ], shirtDark => [ 62, 82, 106 ], trousers => [ 96, 76, 56 ], trousersDark => [ 72, 56, 40 ],
	hair => [ 46, 40, 34 ], eye => [ 200, 255, 170 ], socket => [ 34, 30, 30 ], tooth => [ 222, 214, 180 ],
	shoe => [ 60, 44, 32 ], rib => [ 220, 212, 186 ], belt => [ 150, 126, 88 ],
);
ZombieKit::body();
finish();
