# Usage: perl -w tests/fixB.t <jcode-lib>
use strict;
use warnings;
use Test::More;
my $lib = shift or die "lib?";
require $lib;
my ($ESC_J, $ESC_A) = ("\e\$B", "\e(B");

subtest '1-2 jis2sjis count with X0212' => sub {
    my $s = "${ESC_J}0!0\"\e\$(D0!0\"0#${ESC_A}";
    my $n = jcode::jis2sjis(\$s);
    is $n, 4 + 3, 'X0208 bytes(4) + X0212 chars(3) accumulated';
    is unpack('H*', $s), unpack('H*', "\x88\x9f\x88\xa0" . ("\x81\xac" x 3)), 'output unchanged';
    $s = "\e\$(D0!${ESC_J}0!${ESC_A}";
    is jcode::jis2sjis(\$s), 1 + 2, 'X0212 first then X0208';
};

subtest '2-1 $[ removal' => sub {
    my $s = "\xa4\xa2\xa4\xa4";
    is_deeply [jcode::getcode(\$s)], [4, 'euc'], 'getcode euc';
    $s = "\x82\xa0\x82\xa2\x82\xa4";
    is_deeply [jcode::getcode(\$s)], [6, 'sjis'], 'getcode sjis';
    $s = "\xa4\xa2";  # tie case: same score
    my @r = jcode::getcode(\(my $t = "\x8e\xa1"));
    is jcode::max(3, 5), 5; is jcode::max(5, 3), 5; is jcode::max(4, 4), 4;
    is_deeply [jcode::get_inout("a\e\$\@b\e(Jc")], ["\e\$\@", "\e(J"], 'get_inout';
    is jcode::nocache(), 0, 'nocache (same as original)';
    is jcode::cache(), 1, 'cache (same as original)';
    no warnings 'once';
    like $jcode::modified, qr/fixB/, 'modified marker';
};
done_testing;
