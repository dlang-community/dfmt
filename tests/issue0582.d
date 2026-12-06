module tests.issue0582;

void update()
{
    .notify;
}

void call()
{
    h(
            1,

            2);
}

int leadingDots(bool c)
{
    if (c)
        .notify;
    else
        .other;
    foreach (i; 0 .. 3)
        .tick(i);
    auto x =
        .foo;
    g(
            .a,
            .b);
    return
        .bar;
}

void chain()
{
    auto r = range
        .map!(a => a * 2)
        .array;
}

void trailingComment()
{
    foo(
            a, // one
            b // two
    );
}
