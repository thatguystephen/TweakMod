#!/usr/bin/env perl
# Keeps each package's changelog in its native depiction,
# depictions/<package id>/depiction.json, which Sileo and Irisin draw as the
# package's Changelog tab and depictions/<package id>/index.html shows on the
# web. A package manager fetches the depiction when its page opens, so a new
# entry needs no rebuild of the package.
#
#   perl scripts/changelog.pl add PACKAGE VERSION NOTES.md|- [--date YYYY-MM-DD]
#       Adds VERSION's notes (Markdown, from a file or stdin) at the top of the
#       Changelog tab and sets the Details tab's Version and Updated rows.
#       Refuses a version already listed or older than the newest entry.
#   perl scripts/changelog.pl show PACKAGE [VERSION]
#       Prints VERSION's notes (default the newest), e.g. as release notes.
#   perl scripts/changelog.pl list PACKAGE
#       Prints every version and its date, newest first.
#   perl scripts/changelog.pl check PACKAGES
#       Run by scripts/update-repository.sh over the Packages index: fails on a
#       depiction that would not be drawn, and warns when the newest published
#       version of a package with a depiction has no changelog entry, or its
#       package does not name the depiction (SileoDepiction).
#   perl scripts/changelog.pl format PACKAGE
#       Checks a hand-edited depiction and rewrites it in this script's layout.
use strict;
use warnings;
use utf8;
use JSON::PP ();
use File::Basename qw(dirname);
use File::Spec ();
use File::Temp ();
use POSIX ();

# Paths given on the command line stay relative to where it was run; the
# depictions are found from the repository root.
my $root = dirname(dirname(File::Spec->rel2abs(__FILE__)));
# Messages name files from the repository root.
$SIG{__DIE__} = sub { my ($message) = @_; $message =~ s/\Q$root\E\///g; die $message };
binmode STDOUT, ':encoding(UTF-8)';
binmode STDERR, ':encoding(UTF-8)';

my $json = JSON::PP->new->utf8->canonical->indent->indent_length(2)->space_after;
my @months = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my %known_views = map { $_ => 1 } qw(
  DepictionStackView DepictionAutoStackView DepictionLayerView
  DepictionHeaderView DepictionSubheaderView DepictionLabelView
  DepictionMarkdownView DepictionSeparatorView DepictionSpacerView
  DepictionTableTextView DepictionTableButtonView DepictionButtonView
  DepictionImageView DepictionScreenshotsView DepictionVideoView
  DepictionRatingView DepictionReviewView DepictionMinVersionForceView
);

sub usage {
  die "usage: changelog.pl add PACKAGE VERSION NOTES.md|- [--date YYYY-MM-DD]\n"
    . "       changelog.pl show PACKAGE [VERSION]\n"
    . "       changelog.pl list PACKAGE\n"
    . "       changelog.pl check PACKAGES\n"
    . "       changelog.pl format PACKAGE\n";
}

sub depiction_path {
  my ($package) = @_;
  die "Not a package id: $package\n" unless $package =~ /\A[a-z0-9][a-z0-9.+-]*\z/;
  return "$root/depictions/$package/depiction.json";
}

sub rel { my ($path) = @_; $path =~ s/\A\Q$root\E\///; return $path }

sub slurp {
  my ($path) = @_;
  open my $in, '<:raw', $path or die "Cannot read $path: $!\n";
  local $/;
  return scalar <$in>;
}

# Every problem that would keep a package manager from drawing the page.
sub problems {
  my ($doc) = @_;
  my @problems;
  return ('the root is not an object') unless ref $doc eq 'HASH';
  push @problems, 'the root class is not DepictionTabView'
    unless ($doc->{class} // '') eq 'DepictionTabView';
  return (@problems, 'the root has no tabs') unless ref $doc->{tabs} eq 'ARRAY' && @{ $doc->{tabs} };
  my $index = 0;
  for my $tab (@{ $doc->{tabs} }) {
    $index++;
    unless (ref $tab eq 'HASH') { push @problems, "tab $index is not an object"; next }
    push @problems, "tab $index has no tabname" unless defined $tab->{tabname} && length $tab->{tabname};
    push @problems, "tab $index is not a DepictionStackView"
      unless ($tab->{class} // '') eq 'DepictionStackView';
    unless (ref $tab->{views} eq 'ARRAY') { push @problems, "tab $index has no views"; next }
    for my $view (@{ $tab->{views} }) {
      my $class = ref $view eq 'HASH' ? $view->{class} // '' : '';
      push @problems, "tab $index has a view of unknown class '$class'" unless $known_views{$class};
    }
  }
  return @problems;
}

sub load {
  my ($path) = @_;
  die "$path does not exist. Create the depiction first (see depictions/README.md).\n" unless -f $path;
  my $doc = eval { $json->decode(slurp($path)) };
  die "$path is not valid JSON: $@" unless $doc;
  my @problems = problems($doc);
  die "$path would not be drawn: " . join('; ', @problems) . ".\n" if @problems;
  return $doc;
}

sub save {
  my ($path, $doc) = @_;
  my @problems = problems($doc);
  die "Refusing to write $path: " . join('; ', @problems) . ".\n" if @problems;
  my $tmp = File::Temp->new(DIR => dirname($path), TEMPLATE => '.depiction.XXXXXX', UNLINK => 0);
  binmode $tmp, ':raw';
  print {$tmp} $json->encode($doc) or die "Cannot write $path: $!\n";
  close $tmp or die "Cannot write $path: $!\n";
  chmod 0644, $tmp->filename;
  rename $tmp->filename, $path or die "Cannot replace $path: $!\n";
}

sub changelog_tab {
  my ($doc) = @_;
  my ($tab) = grep { lc($_->{tabname}) eq 'changelog' } @{ $doc->{tabs} };
  return $tab;
}

# Entries, newest first: { version, title, notes (the markdown view) }.
sub entries {
  my ($tab) = @_;
  my @entries;
  my @views = @{ $tab->{views} };
  for my $i (0 .. $#views) {
    next unless $views[$i]{class} eq 'DepictionSubheaderView';
    my ($version) = ($views[$i]{title} // '') =~ /\A\s*v?(\S+)/;
    next unless defined $version;
    my $notes = $i < $#views && $views[$i + 1]{class} eq 'DepictionMarkdownView' ? $views[$i + 1] : undef;
    push @entries, { version => $version, title => $views[$i]{title}, notes => $notes };
  }
  return @entries;
}

# Debian's version order (deb-version(7)), so 1.0.10 is newer than 1.0.9.
sub char_order {
  my ($c) = @_;
  return 0 if $c eq '' || $c =~ /\d/;
  return -1 if $c eq '~';
  return ord($c) if $c =~ /[A-Za-z]/;
  return ord($c) + 256;
}

sub compare_part {
  my ($a, $b) = @_;
  while ($a ne '' || $b ne '') {
    while (($a ne '' && $a !~ /\A\d/) || ($b ne '' && $b !~ /\A\d/)) {
      my $diff = char_order(substr($a, 0, 1)) <=> char_order(substr($b, 0, 1));
      return $diff if $diff;
      substr($a, 0, 1, '');
      substr($b, 0, 1, '');
    }
    my ($an) = $a =~ /\A(\d*)/;
    my ($bn) = $b =~ /\A(\d*)/;
    substr($a, 0, length $an, '');
    substr($b, 0, length $bn, '');
    s/\A0+// for $an, $bn;
    my $diff = length($an) <=> length($bn) || $an cmp $bn;
    return $diff if $diff;
  }
  return 0;
}

sub compare_versions {
  my @parts = map {
    my $v = $_;
    my $epoch = $v =~ s/\A(\d+)://  ? $1 : 0;
    my $revision = $v =~ s/-([^-]*)\z// ? $1 : '';
    [$epoch, $v, $revision];
  } @_;
  return $parts[0][0] <=> $parts[1][0]
    || compare_part($parts[0][1], $parts[1][1])
    || compare_part($parts[0][2], $parts[1][2]);
}

sub display_date {
  my ($iso) = @_;
  my ($y, $m, $d) = $iso =~ /\A(\d{4})-(\d{2})-(\d{2})\z/ or die "Not a date (YYYY-MM-DD): $iso\n";
  die "Not a date: $iso\n" unless $m >= 1 && $m <= 12 && $d >= 1 && $d <= 31;
  return sprintf '%s %d, %d', $months[$m - 1], $d, $y;
}

sub set_row {
  my ($doc, $title, $text) = @_;
  for my $tab (@{ $doc->{tabs} }) {
    for my $view (@{ $tab->{views} }) {
      $view->{text} = $text
        if $view->{class} eq 'DepictionTableTextView' && ($view->{title} // '') eq $title;
    }
  }
}

sub annotate {
  my ($level, $message) = @_;
  $message =~ s/\Q$root\E\///g;
  if ($ENV{GITHUB_ACTIONS}) { print "::$level title=Changelog::$message\n" }
  else { print STDERR "$level: $message\n" }
}

my $command = shift @ARGV // usage();

if ($command eq 'add') {
  my ($date, @args) = (POSIX::strftime('%Y-%m-%d', localtime));
  while (@ARGV) {
    my $arg = shift @ARGV;
    if ($arg eq '--date') { $date = shift @ARGV // usage() }
    else { push @args, $arg }
  }
  my ($package, $version, $notes_file) = @args;
  usage() unless defined $notes_file && @args == 3;
  die "Not a version: $version\n" unless $version =~ /\A(?:\d+:)?[0-9][A-Za-z0-9.+~-]*\z/;
  my $path = depiction_path($package);
  my $doc = load($path);
  my $tab = changelog_tab($doc) or die "$path has no Changelog tab.\n";
  my @entries = entries($tab);
  die "$package $version is already in the changelog.\n" if grep { $_->{version} eq $version } @entries;
  die "$package $version is older than $entries[0]{version}, the newest entry.\n"
    if @entries && compare_versions($version, $entries[0]{version}) < 0;

  my $notes = $notes_file eq '-' ? do { local $/; <STDIN> } : slurp($notes_file);
  utf8::decode($notes);
  $notes =~ s/\r\n?/\n/g;
  $notes =~ s/\A\s+|\s+\z//g;
  die "The notes for $version are empty.\n" unless length $notes;

  my $shown = display_date($date);
  unshift @{ $tab->{views} },
    { class => 'DepictionSubheaderView', title => "$version · $shown" },
    { class => 'DepictionMarkdownView', markdown => $notes, useSpacing => JSON::PP::true };
  set_row($doc, 'Version', $version);
  set_row($doc, 'Updated', $shown);
  save($path, $doc);
  print "Added $package $version ($shown) to " . rel($path) . ".\n";
}
elsif ($command eq 'show') {
  my ($package, $version) = @ARGV;
  usage() unless defined $package;
  my $path = depiction_path($package);
  my $tab = changelog_tab(load($path)) or die "$path has no Changelog tab.\n";
  my @entries = entries($tab);
  my ($entry) = defined $version ? grep { $_->{version} eq $version } @entries : @entries;
  die "$package " . ($version // '') . " has no changelog entry.\n" unless $entry && $entry->{notes};
  print $entry->{notes}{markdown}, "\n";
}
elsif ($command eq 'list') {
  my ($package) = @ARGV;
  usage() unless defined $package;
  my $path = depiction_path($package);
  my $tab = changelog_tab(load($path)) or die "$path has no Changelog tab.\n";
  print "$_->{title}\n" for entries($tab);
}
elsif ($command eq 'format') {
  my ($package) = @ARGV;
  usage() unless defined $package;
  my $path = depiction_path($package);
  save($path, load($path));
  print rel($path), " is valid and formatted.\n";
}
elsif ($command eq 'check') {
  my ($packages_file) = @ARGV;
  usage() unless defined $packages_file;
  my (%newest, $failed);
  {
    open my $in, '<:raw', $packages_file or die "Cannot read $packages_file: $!\n";
    local $/ = '';
    while (my $stanza = <$in>) {
      my %field = $stanza =~ /^([A-Za-z-]+):[ \t]*(.*)$/mg;
      my ($package, $version) = @field{qw(Package Version)};
      next unless defined $package && defined $version;
      $newest{$package} = { version => $version, sileo => $field{SileoDepiction} }
        if !$newest{$package} || compare_versions($version, $newest{$package}{version}) > 0;
    }
  }
  for my $package (sort keys %newest) {
    my $path = "$root/depictions/$package/depiction.json";
    next unless -f $path;
    my $doc = eval { load($path) };
    unless ($doc) { chomp(my $error = $@); annotate('error', $error); $failed = 1; next }
    my $version = $newest{$package}{version};
    my $tab = changelog_tab($doc);
    if (!$tab) {
      annotate('warning', "$path has no Changelog tab.");
    }
    elsif (!grep { $_->{version} eq $version && $_->{notes} } entries($tab)) {
      annotate('warning', "$package $version is published but has no changelog entry: perl scripts/changelog.pl add $package $version NOTES.md");
    }
    annotate('notice', "$package $version does not name its depiction (SileoDepiction), so package managers show its page without the changelog until a build that does is published.")
      unless defined $newest{$package}{sileo};
  }
  exit($failed ? 1 : 0);
}
else {
  usage();
}
