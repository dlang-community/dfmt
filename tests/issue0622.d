module tests.issue0622;

version (Posix):
int a;

version (Posix) : int b;

version (Posix)
: int c;

version (Posix)  : int d;

static if (true):
int e;

debug:
int f;

version (Posix):
int g;
else:
int h;
