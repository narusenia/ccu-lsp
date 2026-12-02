// $exec runs a program at compile time and needs `--trust=full`; $include needs --trust=include.
// error: '$exec' not permitted, trust level must be set to '--trust=full' to permit it.
$exec("echo", { "const int X = 1;" });
fn void main() {}
