# Materials the stations and chests add to the decor kit's (voxel-decor
# materials.pl): the same block patterns with new palettes.
use strict; use warnings;
use DecorKit;

# Woods for the chest tiers.
DecorKit::retex(weathered  => 'oak_plank', 'a8875a', '8c7048', '5e4a30');	# sun-greyed oak
DecorKit::retex(blackwood  => 'oak_plank', '3e3538', '33292c', '231c1e');	# near-black, faintly warm
DecorKit::retex(mythwood   => 'oak_plank', '5a3a86', '4a2e72', '33204f');	# deep violet
DecorKit::retex(royalwood  => 'oak_plank', '6e2f3c', '5a2632', '3e1a22');	# oxblood

# Metals.
DecorKit::retex(steel      => 'stone', '767d88', '8d949e');			# bright bands on dark wood
DecorKit::retex(silver     => 'snow',  'c8ccd4', 'e4e8ee');

# Linings.
DecorKit::retex(velvet     => 'snow',  '4e2a7a', '5e3690');			# legendary lining
DecorKit::retex(crimson_velvet => 'snow', '7a2232', '8c2a3c');

# Stone.
DecorKit::retex(obsidian   => 'stone', '231f2e', '2f2a3c');
DecorKit::retex(soot_brick => 'stone_bricks', '545052', '6a6567', '3d393b', '4a4648');
DecorKit::retex(rune       => 'snow',  '9a6ae0', 'b48af0');			# carved, not lit

# Glass and what is in it (not lit: only the furnace mouth and the forge
# crystal glow).
DecorKit::retex(flask_red  => 'snow', 'c8384a', 'dc5262');
DecorKit::retex(flask_blue => 'snow', '3a6ad8', '5482ea');
DecorKit::retex(flask_gold => 'snow', 'e8b43a', 'f4cc5c');
DecorKit::retex(cork       => 'sand', 'b08a5a', 'c49e6c', '8e6c44');

1;
