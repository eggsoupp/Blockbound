#!/usr/bin/perl
# The potions, as MagicaVoxel models, on the enemy kit (../../voxel-enemies/
# source: VoxLib to model, VoxOut to write).
#
# One bottle shape per tier, after the pack sprites the items use
# (assets/item-icons/sheets/potions.png, see icons.txt):
#   Lesser   a slim vial                      (potions row 13)
#   (plain)  a round flask                    (row 4)
#   Greater  a conical flask on a gold foot   (row 10)
#   Super    a square ornate bottle, gold bands, glowing brew (row 7)
# each in a healing (red) and a mana (blue) brew.
#
# Writes, per potion:
#   ../vox/<Item>.vox                                   the model, one object per part
#   ../previews/<Item>.png                              front 3/4, side, back 3/4
#   src/ReplicatedStorage/Shared/Potions/Models/<Item>.lua   box data the game
#                                                       builds the model from
#                                                       (Shared.Potions.PotionModels)
#
# Roblox axes, voxels of 0.1 studs: +Y up, the bottle stands on y = 0 and
# its axis is x = z = 0. Parts: Glass (drawn see-through), Liquid, Cork,
# Rim (the lip), Trim (gold, the two top tiers).
#
#   perl build.pl
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../../voxel-enemies/source";
use VoxLib;
use VoxOut;

my $root = "$FindBin::Bin/..";
my $repo = "$root/../..";
my $data = "$repo/src/ReplicatedStorage/Shared/Potions/Models";
mkdir "$root/$_" for qw(vox previews);
mkdir "$repo/src/ReplicatedStorage/Shared/Potions";
mkdir $data;

# Brew colours per tier: base, dark (the bottom of the liquid), light (its
# surface). The deeper the tier, the deeper the colour; Super glows.
my %BREW = (
	health => {
		Lesser => [ [ 232, 86, 86 ], [ 186, 52, 60 ], [ 255, 150, 140 ] ],
		Plain => [ [ 210, 34, 46 ], [ 150, 18, 34 ], [ 255, 110, 100 ] ],
		Greater => [ [ 176, 18, 44 ], [ 112, 8, 30 ], [ 236, 72, 92 ] ],
		Super => [ [ 255, 48, 96 ], [ 200, 20, 70 ], [ 255, 150, 180 ] ],
	},
	mana => {
		Lesser => [ [ 118, 176, 255 ], [ 80, 128, 220 ], [ 180, 216, 255 ] ],
		Plain => [ [ 42, 152, 240 ], [ 22, 100, 196 ], [ 130, 210, 255 ] ],
		Greater => [ [ 84, 72, 232 ], [ 52, 40, 170 ], [ 150, 140, 255 ] ],
		Super => [ [ 120, 96, 255 ], [ 80, 52, 220 ], [ 200, 180, 255 ] ],
	},
);

my %ITEM = (
	health => { Lesser => 'LesserHealingPotion', Plain => 'HealthPotion', Greater => 'GreaterHealingPotion', Super => 'SuperHealingPotion' },
	mana => { Lesser => 'LesserManaPotion', Plain => 'ManaPotion', Greater => 'GreaterManaPotion', Super => 'SuperManaPotion' },
);

sub palette {
	my ($kind, $tier) = @_;
	my ($base, $dark, $light) = @{ $BREW{$kind}{$tier} };
	my $glow = $tier eq 'Super';
	color(glass => 214, 236, 246);
	color(glassEdge => 170, 204, 222);
	color(rim => 240, 244, 248);
	color(liquid => @$base, ($glow ? (glow => 1) : ()));
	color(liquidDark => @$dark, ($glow ? (glow => 1) : ()));
	color(liquidLight => @$light, ($glow ? (glow => 1) : ()));
	color(cork => 186, 128, 74);
	color(corkDark => 140, 92, 52);
	color(gold => 236, 186, 64);
	color(goldDark => 176, 120, 30);
}

# Liquid shading by height: dark at the bottom, light on top.
sub brew {
	my ($top) = @_;
	return sub { my (undef, $y) = @_; return $y >= $top ? 'liquidLight' : $y <= 2 ? 'liquidDark' : 'liquid' };
}

my $corkTone = sub { my ($x, $y, $z) = @_; return VoxLib::noise($x, $y, $z, 3) < 0.3 ? 'corkDark' : 'cork' };

# The neck, lip and cork every shape ends in. $y is the neck's first layer.
sub stopper {
	my ($y, $neckH, $neckR, %o) = @_;
	part('Glass', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, $neckR, $y, $y + $neckH - 1, 'glass');
	part('Rim', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, $neckR + 0.7, $y + $neckH, $y + $neckH, $o{goldLip} ? 'gold' : 'rim');
	part('Cork', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, $neckR - 0.4, $y + $neckH - 1, $y + $neckH + ($o{corkH} // 3), $corkTone);
	if ($o{cap}) {
		part('Trim', undef, [ 0, 0, 0 ]);
		cyl('y', 0, 0, $neckR - 0.2, $y + $neckH + ($o{corkH} // 3) + 1, $y + $neckH + ($o{corkH} // 3) + 1, 'gold');
	}
}

# ------------------------------------------------------------------ shapes

# Lesser: a slim vial with a rounded bottom.
sub vial {
	part('Glass', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, 2.5, 2, 8, 'glass');
	ell(0, 2, 0, 2.5, 2.2, 2.5, 'glass');
	cutting(sub { cyl('y', 0, 0, 1.6, 2, 8, 'glass') });
	part('Liquid', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, 1.6, 2, 6, brew(6));
	ell(0, 2, 0, 1.6, 1.3, 1.6, brew(6));
	stopper(9, 1, 1.6, corkH => 2);
}

# Plain: a round flask on a short neck.
sub flask {
	part('Glass', undef, [ 0, 0, 0 ]);
	ell(0, 5, 0, 4.6, 4.6, 4.6, 'glass');
	cutting(sub { ell(0, 5, 0, 3.6, 3.6, 3.6, 'glass') });
	part('Liquid', undef, [ 0, 0, 0 ]);
	masked(sub { $_[1] <= 6 }, sub { ell(0, 5, 0, 3.6, 3.6, 3.6, brew(6)) });
	stopper(9, 2, 1.6);
}

# Greater: a conical flask on a gold foot.
sub cone {
	my $r = sub { my $y = shift; return 5.2 - ($y - 1) * 0.44 };
	for my $y (1 .. 9) {
		part('Glass', undef, [ 0, 0, 0 ]);
		cyl('y', 0, 0, $r->($y), $y, $y, 'glass');
		cutting(sub { cyl('y', 0, 0, $r->($y) - 1, $y, $y, 'glass') }) if $y > 1;
		next if $y > 6;
		part('Liquid', undef, [ 0, 0, 0 ]);
		cyl('y', 0, 0, $r->($y) - 1, $y, $y, brew(6));
	}
	part('Trim', undef, [ 0, 0, 0 ]);
	cyl('y', 0, 0, 5.4, 0, 0, 'gold');
	stopper(10, 2, 1.6, corkH => 3);
}

# Super: a square ornate bottle with gold bands, shoulders and a capped cork.
sub square {
	part('Glass', undef, [ 0, 0, 0 ]);
	box(-4, 1, -4, 4, 9, 4, 'glass');
	box(-3, 10, -3, 3, 10, 3, 'glass');
	box(-2, 11, -2, 2, 11, 2, 'glass');
	cutting(sub { box(-3, 2, -3, 3, 8, 3, 'glass') });
	part('Liquid', undef, [ 0, 0, 0 ]);
	box(-3, 2, -3, 3, 8, 3, brew(8));
	part('Trim', undef, [ 0, 0, 0 ]);
	box(-5, 0, -5, 5, 0, 5, 'gold');
	box(-5, 9, -5, 5, 9, 5, 'goldDark');
	# a gold gem on the front and back
	box(-1, 4, -5, 1, 6, -5, 'gold');
	box(-1, 4, 5, 1, 6, 5, 'gold');
	stopper(12, 2, 1.6, goldLip => 1, corkH => 2, cap => 1);
}

my %SHAPE = (Lesser => \&vial, Plain => \&flask, Greater => \&cone, Super => \&square);
my %DESC = (Lesser => 'slim vial', Plain => 'round flask', Greater => 'conical flask on a gold foot', Super => 'square ornate bottle, gold bands, glowing brew');

for my $kind (qw(health mana)) {
	for my $tier (qw(Lesser Plain Greater Super)) {
		my $name = $ITEM{$kind}{$tier};
		model($name, voxel => 0.1, desc => "$DESC{$tier}, $kind");
		palette($kind, $tier);
		$SHAPE{$tier}->();
		my $m = finish();
		$m->{glassy} = { glass => 1, glassEdge => 1 };
		VoxOut::write_vox($m, "$root/vox/$name.vox");
		my $boxes = VoxOut::write_lua($m, "$data/$name.lua");
		{
			open my $in, '<', "$data/$name.lua" or die $!; local $/; my $lua = <$in>; close $in;
			$lua =~ s{^-- Generated by assets/voxel-enemies/source/build.pl.}{-- Generated by assets/voxel-potions/source/build.pl (do not edit).};
			open my $out, '>', "$data/$name.lua" or die $!; print $out $lua; close $out;
		}
		# The preview renderer has no glass, so it draws the bottle with its glass
		# taken away above the foot: the brew, cork and trim as the game shows them.
		my %see = %$m;
		$see{grid} = { map { $_ => $m->{grid}{$_} } grep { $m->{grid}{$_}[0] ne 'Glass' } keys %{ $m->{grid} } };
		VoxOut::write_preview(\%see, "$root/previews/$name.png", 14);
		my ($lo, $hi) = VoxOut::bounds([ map { [ split /,/ ] } keys %{ $m->{grid} } ]);
		my @size = map { $hi->[$_] - $lo->[$_] + 1 } 0 .. 2;
		printf "%-22s %5d voxels %4d boxes  %s (%.1f x %.1f x %.1f studs)\n", $name, scalar(keys %{ $m->{grid} }), $boxes,
			join('x', @size), map { $_ * 0.1 } @size;
	}
}
