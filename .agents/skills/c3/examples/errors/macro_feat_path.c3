// Wrong habit (C3 <= 0.8.2): @if(env::POSIX). @feat takes bare feature names.
// Correct: @feat(POSIX)
// error: A feature name cannot have a path
fn void foo() @feat(env::POSIX) {}
