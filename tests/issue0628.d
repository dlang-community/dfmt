@safe module issue0628;

@safe version (Posix) void a() {}

@safe version (Posix) @nogc unittest {}

@safe version (Posix) { void b() {} } else { void b() {} }

@safe debug void c() {}

@nogc @safe debug (verbose) { void d() {} }

@safe import std.stdio;
