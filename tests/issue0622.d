module tests.issue0622;

debug = Bar;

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

debug (Foo):
int g;

version (linux) :
package(tests):
int h;

struct S
{
    version (Posix): int i;
    static if (true): int j;
    debug: int k;
}

version (none)
    int l;
else version (Posix):
int m;

version (none)
    int n;
else static if (true):
int o;

debug:
void fun(int x, int* p)
{
    if (x)
        fun(x, p);
    else
        fun(0, p);
    debug ++x;
    debug *p = 1;
}
