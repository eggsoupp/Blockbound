# Star Sprite: a little living star of the Starfall Hollow. A glowing
# five-pointed body with a sleepy face, a small orbiting ring of stardust,
# and a comet tail behind it.
use strict; use warnings;
use VoxLib;

model('StarSprite', voxel => 0.2, desc => 'Little living five-pointed star with a sleepy face, an orbiting stardust ring and a comet tail');

color(star => 255, 230, 120, glow => 1);
color(starCore => 255, 250, 210, glow => 1);
color(starEdge => 240, 180, 70, glow => 1);
color(ring => 160, 140, 255, glow => 1);
color(tail => 130, 170, 255, glow => 1);
color(face => 90, 60, 40);
color(blush => 255, 150, 140);

part('Body', undef, [ 0, 16, 0 ], 'Root: bob, spin');
my @p;
for my $k (0 .. 9) {
	my $a = ($k * 36) * 3.14159 / 180;
	my $r = $k % 2 ? 3.8 : 8;
	push @p, [ sin($a) * $r, 16 + cos($a) * $r ];
}
prism('z', \@p, -1.6, 1.6, sub { my $d = sqrt($_[0]**2 + ($_[1] - 16)**2); $d < 2.8 ? "starCore" : $d > 6 ? 'starEdge' : 'star' });
ell(0, 16, 0, 3.4, 3.4, 2.6, "starCore");
both(sub {
	my $s = shift;
	rbox($s * 1.6, 17, -3, $s * 0.8, 17, -3, 'face');
	rbox($s * 2.4, 15.4, -3, $s * 2.4, 15.4, -3, 'blush');
});
rbox(-0.4, 14.6, -3, 0.4, 14.6, -3, 'face');

part('Ring', 'Body', [ 0, 16, 0 ], 'Ring: orbit');
cyl("y", 0, 0, 7.4, 14, 14, "ring", inner => 6.6);

part('Tail', 'Body', [ 0, 16, 2 ], 'Tail: trail');
chain([ [ 0, 16, 2 ], [ 0, 17, 6 ], [ 0, 18.4, 10 ] ], [ 1.6, 1, 0.5 ], 'tail');
chain([ [ 1, 15, 2 ], [ 1.6, 14.6, 5.4 ] ], [ 0.8, 0.4 ], 'tail');
chain([ [ -1, 15, 2 ], [ -1.6, 14.6, 5.4 ] ], [ 0.8, 0.4 ], 'tail');

finish();
