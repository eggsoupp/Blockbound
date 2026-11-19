#!/usr/bin/perl
# Rigs the pack creatures: every voxel of a source .vox goes to one bone,
# then each bone is written as a rig part for
# ../../voxel-enemies/roblox/BuildEnemyRigs.lua (the builder the
# code-modelled enemies use).
#
#   perl build.pl [Name ...] [--scale N]
#
# Writes, per rigs/<Name>.pl:
#   ../rigged/data/<Name>.lua      parts, pivots, parents, greedy boxes
#   ../rigged/previews/<Name>.png  front 3/4, side, back 3/4, parts + pivots
#   ../rigged/vox/<Name>.vox       MagicaVoxel scene, one object per part
#   ../rigged/rigging.json         the joint table
#
# A spec (rigs/<Name>.pl) returns
#   { name, source, factor, desc, bones => [ { name, parent, pivot, to, r,
#     role, within }, ... ], paint => [ [ bone, [x0,x1], [y0,y1], [z0,z1],
#     colour? ], ... ] }
# in raw voxel coordinates (see maps.pl). Bones are listed parents first.
# A voxel goes to the bone whose capsule (the segment pivot -> `to`, radius
# `r`) is nearest its surface; `within` limits a bone to a box; `paint`
# forces a box (optionally one colour index) onto a bone, later boxes win.
# Then any loose piece of a bone that touches other bones joins the one it
# touches most, so no bone keeps a stray fleck of its neighbour.
use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use lib "$FindBin::Bin/../../voxel-enemies/source";
use VoxRead;
use VoxOut;

my $out = "$FindBin::Bin/../rigged";
my $scale = 0;
my @want;
while (@ARGV) { my $a = shift; if ($a eq '--scale') { $scale = shift } else { push @want, $a } }
mkdir "$out/$_" for ('', 'data', 'previews', 'vox');
my @files = @want ? map { "$FindBin::Bin/rigs/$_.pl" } @want : sort glob("$FindBin::Bin/rigs/*.pl");

my %rig;
if (-e "$out/rigging.json") {
	open my $fh, '<', "$out/rigging.json"; local $/; my $txt = <$fh>; close $fh;
	while ($txt =~ /^  "(\w+)": (\{.*\}),?$/mg) { $rig{$1} = $2 }
}

sub segdist {
	my ($p, $a, $b) = @_;
	my @ab = map { $b->[$_] - $a->[$_] } 0 .. 2;
	my @ap = map { $p->[$_] - $a->[$_] } 0 .. 2;
	my $len = $ab[0] ** 2 + $ab[1] ** 2 + $ab[2] ** 2;
	my $t = $len > 0 ? ($ap[0] * $ab[0] + $ap[1] * $ab[1] + $ap[2] * $ab[2]) / $len : 0;
	$t = 0 if $t < 0; $t = 1 if $t > 1;
	return sqrt(($ap[0] - $ab[0] * $t) ** 2 + ($ap[1] - $ab[1] * $t) ** 2 + ($ap[2] - $ab[2] * $t) ** 2);
}

sub inbox {
	my ($p, $box) = @_;
	for my $i (0 .. 2) {
		my $r = $box->[$i] or next;
		return 0 if $p->[$i] < $r->[0] || $p->[$i] > $r->[1];
	}
	return 1;
}

my @N6 = ([ 1, 0, 0 ], [ -1, 0, 0 ], [ 0, 1, 0 ], [ 0, -1, 0 ], [ 0, 0, 1 ], [ 0, 0, -1 ]);

sub mmul { my ($a, $b) = @_; [ map { my $i = $_; [ map { my $j = $_; $a->[$i][0] * $b->[0][$j] + $a->[$i][1] * $b->[1][$j] + $a->[$i][2] * $b->[2][$j] } 0 .. 2 ] } 0 .. 2 ] }
sub mvec { my ($a, $v) = @_; [ map { $a->[$_][0] * $v->[0] + $a->[$_][1] * $v->[1] + $a->[$_][2] * $v->[2] } 0 .. 2 ] }
sub rot {
	my ($rx, $ry, $rz) = @_;	# Roblox CFrame.Angles order: X, then Y, then Z (R = Rx * Ry * Rz)
	my ($cx, $sx, $cy, $sy, $cz, $sz) = (cos $rx, sin $rx, cos $ry, sin $ry, cos $rz, sin $rz);
	my $X = [ [ 1, 0, 0 ], [ 0, $cx, -$sx ], [ 0, $sx, $cx ] ];
	my $Y = [ [ $cy, 0, $sy ], [ 0, 1, 0 ], [ -$sy, 0, $cy ] ];
	my $Z = [ [ $cz, -$sz, 0 ], [ $sz, $cz, 0 ], [ 0, 0, 1 ] ];
	return mmul(mmul($X, $Y), $Z);
}

# A test pose beside the rest sheet: each bone turned by `pose` in the spec
# (radians, X Y Z as CFrame.Angles), or by default every limb pitched
# alternately forward and back. A pivot in the wrong place shows as a limb
# that comes off or swings through the body.
sub write_posed {
	my ($m, $s, $path, $sc) = @_;
	my %pose = %{ $s->{pose} || {} };
	unless ($s->{pose}) {
		my $i = 0;
		for my $b (@{ $s->{bones} }) {
			next unless defined $b->{parent};
			$pose{ $b->{name} } = [ ($i++ % 2 ? -0.6 : 0.6), 0, 0 ];
		}
	}
	my %X;
	for my $b (@{ $s->{bones} }) {
		my $p = $m->{joints}{ $b->{name} }{pivot};
		my $R = rot(@{ $pose{ $b->{name} } || [ 0, 0, 0 ] });
		my $Rp = mvec($R, $p);
		my $local = [ $R, [ map { $p->[$_] - $Rp->[$_] } 0 .. 2 ] ];
		if (defined $b->{parent}) {
			my ($PR, $Pt) = @{ $X{ $b->{parent} } };
			my $t = mvec($PR, $local->[1]);
			$X{ $b->{name} } = [ mmul($PR, $R), [ map { $t->[$_] + $Pt->[$_] } 0 .. 2 ] ];
		} else {
			$X{ $b->{name} } = $local;
		}
	}
	my %g;
	while (my ($k, $v) = each %{ $m->{grid} }) {
		my @p = split /,/, $k;
		my ($R, $t) = @{ $X{ $v->[0] } };
		for my $o ([ -.25, -.25, -.25 ], [ .25, -.25, -.25 ], [ -.25, .25, -.25 ], [ .25, .25, -.25 ], [ -.25, -.25, .25 ], [ .25, -.25, .25 ], [ -.25, .25, .25 ], [ .25, .25, .25 ]) {
			my $q = mvec($R, [ map { $p[$_] + $o->[$_] } 0 .. 2 ]);
			my $key = join ',', map { int($q->[$_] + $t->[$_] + ($q->[$_] + $t->[$_] < 0 ? -0.5 : 0.5)) } 0 .. 2;
			$g{$key} //= $v;
		}
	}
	# A pivot rides its parent (it is the point where the two meet).
	my %piv;
	for my $n (keys %{ $m->{joints} }) {
		my $j = $m->{joints}{$n};
		my ($R, $t) = @{ $X{ $j->{parent} // $n } };
		my $q = mvec($R, $j->{pivot});
		$piv{$n} = { %$j, pivot => [ map { $q->[$_] + $t->[$_] } 0 .. 2 ] };
	}
	my $posed = { %$m, grid => \%g, joints => \%piv };
	my $pi = 3.14159265;
	my @views = (
		VoxOut::render_view($posed, 90 * $pi / 180, 8 * $pi / 180, $sc, 'color'),
		VoxOut::render_view($posed, 35 * $pi / 180, 18 * $pi / 180, $sc, 'parts'),
		VoxOut::render_view($posed, 0, 10 * $pi / 180, $sc, 'parts'),
	);
	my $W = 0; my $H = 0;
	for (@views) { $W += $_->{w}; $H = $_->{h} if $_->{h} > $H }
	my @px = ([ 30, 32, 40 ]) x ($W * $H);
	my $ox = 0;
	for my $v (@views) {
		for my $y (0 .. $v->{h} - 1) { for my $x (0 .. $v->{w} - 1) { $px[ ($y + $H - $v->{h}) * $W + $ox + $x ] = $v->{px}[ $y * $v->{w} + $x ] } }
		$ox += $v->{w};
	}
	VoxOut::png($path, $W, $H, \@px);
}

for my $file (@files) {
	my $s = do $file;
	die "$file: $@ $!" unless $s;
	my $name = $s->{name};
	my $src = $s->{source} =~ m{/} ? $s->{source} : "$FindBin::Bin/../vox/$s->{source}";
	my $v = VoxRead::load($src, $s->{factor} // 1);
	my @bones = @{ $s->{bones} };
	my %bi; $bi{ $bones[$_]{name} } = $_ for 0 .. $#bones;
	for my $b (@bones) {
		die "$name: parent $b->{parent} of $b->{name} must come first\n"
			if defined $b->{parent} && !(defined $bi{ $b->{parent} } && $bi{ $b->{parent} } < $bi{ $b->{name} });
		$b->{to} //= $b->{pivot};
		$b->{r} //= 0;
	}

	# Nearest capsule, then paint.
	my %label; my %col;
	for my $p (@{ $v->{vox} }) {
		my $k = "$p->[0],$p->[1],$p->[2]";
		$col{$k} = $p->[3];
		my ($best, $bd) = (undef, 1e9);
		for my $i (0 .. $#bones) {
			my $b = $bones[$i];
			next if $b->{within} && !inbox($p, $b->{within});
			next if $b->{nocapsule};
			my $d = segdist($p, $b->{pivot}, $b->{to}) - $b->{r};
			($best, $bd) = ($i, $d) if $d < $bd;
		}
		unless (defined $best) {
			# No bone's box holds it: the nearest capsule, boxes aside.
			for my $i (0 .. $#bones) {
				my $d = segdist($p, $bones[$i]{pivot}, $bones[$i]{to}) - $bones[$i]{r};
				($best, $bd) = ($i, $d) if $d < $bd;
			}
		}
		$label{$k} = $best // 0;
	}
	for my $pt (@{ $s->{paint} || [] }) {
		my ($bn, @box) = @$pt;
		my $only = ref $box[3] ? undef : $box[3];
		die "$name: paint names unknown bone $bn\n" unless defined $bi{$bn};
		for my $k (keys %label) {
			my @p = split /,/, $k;
			next unless inbox(\@p, \@box);
			next if defined $only && $col{$k} != $only;
			$label{$k} = $bi{$bn};
		}
	}

	# Loose pieces join the bone they touch most (a few passes).
	unless ($s->{keep_loose}) {
		for my $pass (1 .. 4) {
			my $moved = 0;
			my %seen;
			my %comps;	# bone -> list of components
			for my $start (keys %label) {
				next if $seen{$start};
				my $l = $label{$start};
				my @c = ($start); $seen{$start} = 1;
				my %touch;
				for (my $i = 0; $i < @c; $i++) {
					my ($x, $y, $z) = split /,/, $c[$i];
					for my $d (@N6) {
						my $k = ($x + $d->[0]) . ',' . ($y + $d->[1]) . ',' . ($z + $d->[2]);
						next unless exists $label{$k};
						if ($label{$k} == $l) { unless ($seen{$k}) { $seen{$k} = 1; push @c, $k } }
						else { $touch{ $label{$k} }++ }
					}
				}
				push @{ $comps{$l} }, [ \@c, \%touch ];
			}
			for my $l (keys %comps) {
				my @cs = sort { @{ $b->[0] } <=> @{ $a->[0] } } @{ $comps{$l} };
				shift @cs;	# the bone keeps its largest piece
				for my $c (@cs) {
					# The neighbour it touches most, preferring one whose box
					# holds the piece (a stray bit of tunic must not become shin).
					my @mid = (0, 0, 0);
					for (@{ $c->[0] }) { my @q = split /,/; $mid[$_] += $q[$_] / @{ $c->[0] } for 0 .. 2 }
					my @order = sort { $c->[1]{$b} <=> $c->[1]{$a} } keys %{ $c->[1] };
					my ($to) = grep { !$bones[$_]{within} || inbox(\@mid, $bones[$_]{within}) } @order;
					$to //= $order[0];
					next unless defined $to;	# floating on its own: stays
					next if $bones[$l]{keep_pieces};
					$label{$_} = $to for @{ $c->[0] };
					$moved += @{ $c->[0] };
				}
			}
			last unless $moved;
		}
	}

	# The pack fills its interiors black. A joint cuts through that, so every
	# hidden voxel takes the colour of the nearest surface voxel of its own
	# bone (one breadth-first pass inward), and a bent joint shows solid fur
	# or scale instead of a black slab.
	{
		my @front;
		my %got;
		for my $k (keys %label) {
			my ($x, $y, $z) = split /,/, $k;
			my $hidden = 1;
			for my $d (@N6) { unless (exists $label{ ($x + $d->[0]) . ',' . ($y + $d->[1]) . ',' . ($z + $d->[2]) }) { $hidden = 0; last } }
			unless ($hidden) { $got{$k} = $col{$k}; push @front, $k }
		}
		while (@front) {
			my @next;
			for my $k (@front) {
				my ($x, $y, $z) = split /,/, $k;
				for my $d (@N6) {
					my $n = ($x + $d->[0]) . ',' . ($y + $d->[1]) . ',' . ($z + $d->[2]);
					next if !exists $label{$n} || exists $got{$n} || $label{$n} != $label{$k};
					$got{$n} = $got{$k};
					push @next, $n;
				}
			}
			@front = @next;
		}
		$col{$_} = $got{$_} for keys %got;
	}

	# Joint centring: a pivot read off the maps can sit at the edge of a
	# limb, and then a raised arm swings its forearm out of line. Each
	# non-root pivot moves (across the bone only, not along it) to the
	# middle of the child's own cross-section where it joins its parent.
	for my $i (1 .. $#bones) {
		my $b = $bones[$i];
		next if $b->{fixed};
		my $p = $b->{pivot};
		my @d = map { $b->{to}[$_] - $p->[$_] } 0 .. 2;
		my $len = sqrt($d[0] ** 2 + $d[1] ** 2 + $d[2] ** 2);
		next if $len < 1;
		@d = map { $_ / $len } @d;
		my @sum = (0, 0, 0); my $n = 0;
		for my $k (keys %label) {
			next unless $label{$k} == $i;
			my @v = split /,/, $k;
			my @r = map { $v[$_] - $p->[$_] } 0 .. 2;
			my $along = $r[0] * $d[0] + $r[1] * $d[1] + $r[2] * $d[2];
			next if $along < -0.5 || $along > 2.5;
			$sum[$_] += $v[$_] for 0 .. 2;
			$n++;
		}
		next if $n < 3;
		my @c = map { $sum[$_] / $n - $p->[$_] } 0 .. 2;
		my $along = $c[0] * $d[0] + $c[1] * $d[1] + $c[2] * $d[2];
		my @move = map { $c[$_] - $along * $d[$_] } 0 .. 2;
		my $dist = sqrt($move[0] ** 2 + $move[1] ** 2 + $move[2] ** 2);
		next if $dist < 0.75;
		printf "  %s.%s pivot moved %.1f voxels to the joint's centre\n", $name, $b->{name}, $dist if $dist > 1.5;
		$b->{pivot} = [ map { $p->[$_] + $move[$_] } 0 .. 2 ];
	}

	# Recentre: X/Z on the bounding box centre, the floor at Y = 0.
	my ($lo, $hi) = VoxOut::bounds($v->{vox});
	my @off = (int(($lo->[0] + $hi->[0]) / 2), $lo->[1], int(($lo->[2] + $hi->[2]) / 2));
	# `turn` spins a source built facing +Z round to face -Z like the rest
	# (spec coordinates stay raw; its "Left" bones are the raw high-X side).
	my @sgn = $s->{turn} ? (-1, 1, -1) : (1, 1, 1);
	my %used; my @colors;
	my %grid;
	for my $k (keys %label) {
		my @p = split /,/, $k;
		my $c = $col{$k};
		unless ($used{$c}) {
			my $rgb = $v->{pal}[$c] || [ 255, 0, 255 ];
			push @colors, [ "c$c", @$rgb ];
			$used{$c} = scalar @colors;
		}
		$grid{ join ',', map { $sgn[$_] * ($p[$_] - $off[$_]) } 0 .. 2 } = [ $bones[ $label{$k} ]{name}, $used{$c} ];
	}
	my $m = {
		name => $name, voxel => $s->{voxel} // 0.1, desc => $s->{desc} // '',
		grid => \%grid, colors => \@colors, glow => {}, parts => [ map { $_->{name} } @bones ],
		joints => { map { my $b = $_; ($b->{name} => {
			parent => $b->{parent},
			pivot => [ map { $sgn[$_] * ($b->{pivot}[$_] - $off[$_]) } 0 .. 2 ],
			role => $b->{role} // '',
		}) } @bones },
	};
	VoxOut::write_vox($m, "$out/vox/$name.vox");
	my $boxes = VoxOut::write_lua($m, "$out/data/$name.lua");
	my $size = $hi->[1] - $lo->[1] + 1;
	my $sc = $scale || ($size > 80 ? 3 : $size > 50 ? 4 : 6);
	VoxOut::write_preview($m, "$out/previews/$name.png", $sc);
	write_posed($m, $s, "$out/previews/${name}_pose.png", $sc);

	my $by = VoxOut::parts_of($m);
	my @j;
	for my $b (@bones) {
		my $n = scalar @{ $by->{ $b->{name} } || [] };
		warn "  ! $name.$b->{name} has no voxels\n" unless $n;
		my $jt = $m->{joints}{ $b->{name} };
		push @j, sprintf '"%s": {"parent": %s, "pivot": [%s], "voxels": %d, "role": "%s"}', $b->{name},
			defined $jt->{parent} ? "\"$jt->{parent}\"" : 'null', join(', ', map { 0 + sprintf('%.2f', $_) } @{ $jt->{pivot} }), $n, $jt->{role};
	}
	my @dims = map { $hi->[$_] - $lo->[$_] + 1 } 0 .. 2;
	$rig{$name} = sprintf '{"source": "%s", "voxel_studs": %s, "size_voxels": [%s], "voxels": %d, "boxes": %d, "parts": {%s}}',
		$s->{source}, $m->{voxel}, join(', ', @dims), scalar(keys %grid), $boxes, join(', ', @j);
	printf "%-18s %6d voxels %3d parts %5d boxes  %s\n", $name, scalar(keys %grid), scalar(@bones), $boxes,
		join(' ', map { "$_->{name}:" . scalar(@{ $by->{ $_->{name} } || [] }) } @bones);
}

open my $fh, '>', "$out/rigging.json" or die $!;
print $fh "{\n" . join(",\n", map { "  \"$_\": $rig{$_}" } sort keys %rig) . "\n}\n";
close $fh;
