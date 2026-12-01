#!/usr/bin/perl
# Builds the crafting stations and chests in designs/*.pl, on the decor kit
# (../../voxel-decor/source/DecorKit.pm, same textures and materials):
#   ../vox/<Id>.vox             MagicaVoxel model, one object per part
#   ../roblox/data/<Id>.lua     greedy-merged boxes + hinge / lights for
#                               ../roblox/BuildStations.lua
#   ../previews/<Id>.png        front 3/4 and back 3/4
#   ../previews/_sheet.png      every model, front 3/4
# A chest (opens(...) in its design) is also written open, as <Id>Open: its
# Lid parts turned 90 degrees up and back about the hinge line.
#
# Every model is checked for left-right symmetry (x -> -1-x): the shape, the
# part and the material of each voxel. A design that is asymmetric on purpose
# says so with asym('why'); anything else with a stray voxel fails the build.
# Usage: perl build.pl [Id ...]
use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use lib "$FindBin::Bin/../../voxel-decor/source";
use lib "$FindBin::Bin/../../voxel-enemies/source";
use POSIX qw(floor);
use VoxLib;
use VoxOut;
use DecorKit;

my $root = "$FindBin::Bin/..";
my $repo = "$root/../..";
my %want = map { $_ => 1 } @ARGV;
mkdir "$root/$_" for qw(vox roblox roblox/data previews);

# Per-piece extras the decor kit has no slot for, keyed by piece id.
our %EXTRA;
# hinged: the hinge line (voxel edges y, z) the lid swings about in game.
# opens: the same, and an <Id>Open model written with the lid up.
sub main::hinged { my ($id, $hingeY, $hingeZ) = @_; $EXTRA{$id}{hinge} = [ $hingeY, $hingeZ ] }
sub main::opens { my ($id, $hingeY, $hingeZ) = @_; $EXTRA{$id}{hinge} = $EXTRA{$id}{opens} = [ $hingeY, $hingeZ ] }
sub main::asym { my ($id, $why) = @_; $EXTRA{$id}{asym} = $why }

DecorKit::load_textures("$repo/assets/item-icons/source/icons.txt");
require "$repo/assets/voxel-decor/source/materials.pl";
require "$FindBin::Bin/materials.pl";
for my $file (sort glob("$FindBin::Bin/designs/*.pl")) {
	do $file or die "$file: " . ($@ || $!);
}

my @all = DecorKit::pieces();

# ---------------------------------------------------------------- open chests

# Lid voxels turned 90 degrees about the hinge line (y = hy, z = hz in voxel
# edges): the front comes up and over, the lid stands behind the body with
# its underside to the front.
sub opened {
	my ($m, $hy, $hz) = @_;
	my %o = %$m;
	$o{name} = "$m->{name}Open";
	my %g;
	my @lid;
	while (my ($k, $v) = each %{ $m->{grid} }) {
		if ($v->[0] =~ /^Lid/) { push @lid, [ $k, $v ] } else { $g{$k} = $v }
	}
	my $clash = 0;
	for (sort { $a->[0] cmp $b->[0] } @lid) {
		my ($x, $y, $z) = split /,/, $_->[0];
		my $k = $x . ',' . ($hy + ($z - $hz)) . ',' . ($hz - 1 - ($y - $hy));
		if (exists $g{$k}) { $clash++; next }
		$g{$k} = $_->[1];
	}
	die "$o{name}: $clash lid voxels land on the body\n" if $clash;
	$o{grid} = \%g;
	return \%o;
}

# ---------------------------------------------------------------- checks

sub material { my ($m, $v) = @_; my $n = $m->{colors}[ $v->[1] - 1 ][0]; $n =~ s/\.\d+$//; return "$v->[0]|$n" }

# Voxels with no mirror image across x = -0.5 (same part, same material).
sub asymmetric {
	my ($m) = @_;
	my $g = $m->{grid};
	my $bad = 0;
	while (my ($k, $v) = each %$g) {
		my ($x, $y, $z) = split /,/, $k;
		my $w = $g->{ (-1 - $x) . ",$y,$z" };
		$bad++ unless $w && material($m, $w) eq material($m, $v);
	}
	return $bad;
}

my (@bad, @models);
for my $m (@all) {
	my $id = $m->{name};
	my ($lo, $hi) = VoxOut::bounds([ map { [ split /,/ ] } keys %{ $m->{grid} } ]);
	push @bad, sprintf('%s spans x %d..%d y %d..%d z %d..%d, outside its cell', $id, $lo->[0], $hi->[0], $lo->[1], $hi->[1], $lo->[2], $hi->[2])
		if $lo->[0] < -8 || $hi->[0] > 7 || $lo->[1] < 0 || $hi->[1] > 15 || $lo->[2] < -8 || $hi->[2] > 7;
	my $asym = asymmetric($m);
	my $why = $EXTRA{$id}{asym};
	push @bad, "$id: $asym voxels have no mirror image" if $asym && !$why;
	$m->{report} = $asym ? "asymmetric $asym ($why)" : 'symmetric';
	push @models, $m;
	if (my $h = $EXTRA{$id}{opens}) {
		my $o = opened($m, @$h);
		my $oa = asymmetric($o);
		push @bad, "$o->{name}: $oa voxels have no mirror image" if $oa && !$why;
		my ($olo) = VoxOut::bounds([ map { [ split /,/ ] } keys %{ $o->{grid} } ]);
		push @bad, "$o->{name} reaches z $olo->[2], behind its cell" if $olo->[2] < -8;
		$o->{report} = $oa ? "asymmetric $oa" : 'symmetric';
		push @models, $o;
	}
}
die "Refused:\n  " . join("\n  ", @bad) . "\n" if @bad;

# ---------------------------------------------------------------- .vox

sub vchunk { my ($id, $c, $k) = @_; $k //= ''; return $id . pack('VV', length $c, length $k) . $c . $k }
sub vstr { my $s = shift; return pack('V', length $s) . $s }
sub vdict { my %d = @_; my $o = pack('V', scalar keys %d); $o .= vstr($_) . vstr($d{$_}) for sort keys %d; return $o }

# Cell frame (x right, y up, front +Z) -> MagicaVoxel (x, y, z up), front
# facing MagicaVoxel's front (-y). Same mapping as the decor build.
sub write_vox {
	my ($m, $path) = @_;
	my $by = VoxOut::parts_of($m);
	my (@shapes, $body);
	$body = '';
	for my $name (@{ $m->{parts} }) {
		my @v = sort { $a->[0] <=> $b->[0] || $a->[1] <=> $b->[1] || $a->[2] <=> $b->[2] }
			map { [ $_->[0] + 8, 7 - $_->[2], $_->[1], $_->[3] ] } @{ $by->{$name} || [] };
		next unless @v;
		my ($lo, $hi) = VoxOut::bounds(\@v);
		my @size = map { $hi->[$_] - $lo->[$_] + 1 } 0 .. 2;
		my $xyzi = pack('V', scalar @v);
		$xyzi .= pack('CCCC', $_->[0] - $lo->[0], $_->[1] - $lo->[1], $_->[2] - $lo->[2], $_->[3]) for @v;
		$body .= vchunk('SIZE', pack('VVV', @size)) . vchunk('XYZI', $xyzi);
		my @t = map { $lo->[$_] + floor($size[$_] / 2) - ($_ == 2 ? 0 : 8) } 0 .. 2;
		push @shapes, [ $name, "@t" ];
	}
	my ($scene, @kids) = ('');
	my $n = 2;
	for my $i (0 .. $#shapes) {
		push @kids, $n;
		$scene .= vchunk('nTRN', pack('V', $n) . vdict(_name => $shapes[$i][0]) . pack('VVVV', $n + 1, 0xffffffff, 0, 1) . vdict(_t => $shapes[$i][1]));
		$scene .= vchunk('nSHP', pack('V', $n + 1) . vdict() . pack('VV', 1, $i) . vdict());
		$n += 2;
	}
	my $rootn = vchunk('nTRN', pack('V', 0) . vdict(_name => $m->{name}) . pack('VVVV', 1, 0xffffffff, 0, 1) . vdict());
	my $grp = vchunk('nGRP', pack('V', 1) . vdict() . pack('V', scalar @kids) . pack('V*', @kids));
	my $layer = vchunk('LAYR', pack('V', 0) . vdict(_name => $m->{name}) . pack('V', 0xffffffff));
	my $rgba = '';
	for my $i (0 .. 255) {
		my $c = $m->{colors}[$i];
		$rgba .= $c ? pack('CCCC', @$c[ 1 .. 3 ], 255) : pack('CCCC', 0, 0, 0, 255);
	}
	my $matl = '';
	for my $i (0 .. $#{ $m->{colors} }) {
		next unless $m->{glow}{ $m->{colors}[$i][0] };
		$matl .= vchunk('MATL', pack('V', $i + 1) . vdict(_type => '_emit', _emit => '0.6', _flux => '1', _ldr => '0'));
	}
	die "$m->{name}: more than 255 colours\n" if @{ $m->{colors} } > 255;
	open my $fh, '>:raw', $path or die "$path: $!";
	print $fh 'VOX ' . pack('V', 200) . vchunk('MAIN', '', $body . $rootn . $grp . $scene . $layer . vchunk('RGBA', $rgba) . $matl);
	close $fh;
}

# ---------------------------------------------------------------- box data

sub num { my $n = sprintf('%.3f', shift); $n =~ s/\.?0+$//; $n = '0' if $n eq '-0'; return $n }
sub luavec { return '{ ' . join(', ', map { num($_) } @_) . ' }' }

sub write_data {
	my ($m, $path) = @_;
	my $by = VoxOut::parts_of($m);
	my $meta = $m->{meta};
	my $o = "-- Generated by assets/voxel-stations/source/build.pl from designs/. Cell frame in\n";
	$o .= "-- voxels of 0.25 studs: +X right, +Y up, front +Z, voxel i spans [i, i+1).\n";
	$o .= "-- box = x,y,z (min voxel), w,h,d, colour index. hinge and glows in studs.\n";
	$o .= "return {\n\tname = \"$m->{name}\",\n\tvoxel = 0.25,\n";
	my $h = $EXTRA{ $meta->{id} }{hinge};
	$o .= "\thinge = " . luavec(0, $h->[0] * 0.25, $h->[1] * 0.25) . ",\n" if $h && $m->{name} eq $meta->{id};
	if (@{ $meta->{glows} }) {
		$o .= "\tglows = {\n";
		$o .= "\t\t{ at = " . luavec(@{ $_->{at} }) . ", range = " . num($_->{range}) . ", color = " . luavec(@{ $_->{color} }) . " },\n" for @{ $meta->{glows} };
		$o .= "\t},\n";
	}
	$o .= "\tcolors = {\n";
	for (@{ $m->{colors} }) { $o .= sprintf "\t\t{ %d, %d, %d, %s },\n", @$_[ 1 .. 3 ], $m->{glow}{ $_->[0] } ? 'true' : 'false' }
	$o .= "\t},\n\tparts = {\n";
	my $total = 0;
	for my $name (@{ $m->{parts} }) {
		my $b = VoxOut::boxes_of($by->{$name} || []);
		next unless @$b;
		$total += @$b;
		$o .= sprintf "\t\t{ name = \"%s\", boxes = \"%s\" },\n", $name, join(';', map { join ',', @$_ } @$b);
	}
	$o .= "\t},\n}\n";
	open my $fh, '>', $path or die "$path: $!"; print $fh $o; close $fh;
	return $total;
}

# ---------------------------------------------------------------- previews

my $PI = 3.14159265;
sub view { my ($m, $yawDeg, $pitchDeg, $scale) = @_; return VoxOut::render_view($m, $yawDeg * $PI / 180, $pitchDeg * $PI / 180, $scale, 'color') }

sub compose {
	my ($views, $cols, $cellW, $cellH, $bg, $path) = @_;
	my $rows = int((@$views + $cols - 1) / $cols);
	my ($W, $H) = ($cols * $cellW, $rows * $cellH);
	my @px = ($bg) x ($W * $H);
	for my $i (0 .. $#$views) {
		my $v = $views->[$i];
		my $ox = ($i % $cols) * $cellW + int(($cellW - $v->{w}) / 2);
		my $oy = int($i / $cols) * $cellH + ($cellH - $v->{h}) - 4;
		for my $y (0 .. $v->{h} - 1) {
			next if $oy + $y < 0;
			for my $x (0 .. $v->{w} - 1) {
				next if $ox + $x < 0 || $ox + $x >= $W;
				my $c = $v->{px}[ $y * $v->{w} + $x ];
				next if $c == $v->{bg};
				$px[ ($oy + $y) * $W + $ox + $x ] = $c;
			}
		}
	}
	VoxOut::png($path, $W, $H, \@px);
}

# ---------------------------------------------------------------- run

my @sheet;
for my $m (@models) {
	my $id = $m->{name};
	push @sheet, view($m, 215, 22, 4);
	next if %want && !$want{$id} && !$want{ $m->{meta}{id} };
	write_vox($m, "$root/vox/$id.vox");
	my $boxes = write_data($m, "$root/roblox/data/$id.lua");
	my $front = view($m, 215, 22, 8);
	my $back = view($m, 35, 22, 8);
	my $side = view($m, 270, 10, 8);
	my $cw = (sort { $b <=> $a } map { $_->{w} } $front, $back, $side)[0];
	my $ch = (sort { $b <=> $a } map { $_->{h} } $front, $back, $side)[0];
	compose([ $front, $back, $side ], 3, $cw + 8, $ch + 8, [ 52, 58, 70 ], "$root/previews/$id.png");
	printf "%-20s %5d voxels %4d boxes %3d colours  %s\n", $id, scalar(keys %{ $m->{grid} }), $boxes, scalar @{ $m->{colors} }, $m->{report};
}
compose(\@sheet, 6, 150, 150, [ 52, 58, 70 ], "$root/previews/_sheet.png") unless %want;
print scalar(@models) . " models\n";
