module dfmt.editorconfig;
import std.regex : ctRegex;

static if (__VERSION__ >= 2067)
    public import std.traits : FieldNameTuple;
else
{
    private enum NameOf(alias T) = T.stringof;
    template FieldNameTuple(T)
    {
        import std.typetuple : staticMap;
        import std.traits : isNested;

        static if (is(T == struct) || is(T == union))
            alias FieldNameTuple = staticMap!(NameOf, T.tupleof[0 .. $ - isNested!T]);
        else static if (is(T == class))
            alias FieldNameTuple = staticMap!(NameOf, T.tupleof);
        else
            alias FieldNameTuple = TypeTuple!"";
    }
}

private auto headerRe = ctRegex!(`^\s*\[([^\n]+)\]\s*(:?#.*)?$`);
private auto propertyRe = ctRegex!(`^\s*([\w_]+)\s*=\s*([\w_]+)\s*[#;]?.*$`);
private auto commentRe = ctRegex!(`^\s*[#;].*$`);

enum OptionalBoolean : ubyte
{
    _unspecified = 3,
    t = 1,
    f = 0
}

enum IndentStyle : ubyte
{
    _unspecified,
    tab,
    space
}

enum EOL : ubyte
{
    _unspecified,
    _default,
    lf,
    cr,
    crlf
}

mixin template StandardEditorConfigFields()
{
    string pattern;
    OptionalBoolean root;
    EOL end_of_line;
    OptionalBoolean insert_final_newline;
    string charset;
    IndentStyle indent_style;
    int indent_size = -1;
    int tab_width = -1;
    OptionalBoolean trim_trailing_whitespace;
    int max_line_length = -1;

    /**
     * Merges the properties that are set in `other` into this configuration.
     * Properties that are unspecified in `other` keep their current value.
     * The section is applied only if its pattern matches `matchPath`.
     *
     * Params:
     *     other = the section to merge in
     *     matchPath = path of the target file relative to the directory
     *         containing the `.editorconfig` file that defined `other`
     */
    void merge(ref const typeof(this) other, const string matchPath)
    {
        import dfmt.globmatch_editorconfig : globMatchEditorConfig;
        import std.array : front, popFront, empty, save;

        if (other.pattern is null || !ecMatch(matchPath, other.pattern))
            return;
        foreach (N; FieldNameTuple!(typeof(this)))
        {
            alias T = typeof(mixin(N));
            const otherN = mixin("other." ~ N);
            auto thisN = &mixin("this." ~ N);
            static if (N == "pattern")
                continue;
            else static if (is(T == enum))
                *thisN = otherN != T._unspecified ? otherN : *thisN;
            else static if (is(T == int))
                *thisN = otherN != -1 ? otherN : *thisN;
            else static if (is(T == string))
                *thisN = otherN !is null ? otherN : *thisN;
            else
                static assert(false);
        }
    }

    /**
     * Matches an EditorConfig section pattern against a file path. Patterns
     * without a slash match the base name of the file; patterns containing a
     * slash match the whole path relative to the config directory. A leading
     * slash anchors the pattern to the config directory.
     *
     * Params:
     *     matchPath = the file path to match
     *     patt = the section pattern
     * Returns:
     *     true if the pattern matches the file
     */
    private bool ecMatch(string matchPath, string patt)
    {
        import std.algorithm : canFind, startsWith;
        import std.path : baseName;
        import dfmt.globmatch_editorconfig : globMatchEditorConfig;

        if (!patt.canFind("/"))
            matchPath = matchPath.baseName;
        else if (patt.startsWith("/"))
            patt = patt[1 .. $];
        return matchPath.globMatchEditorConfig(patt);
    }
}

unittest
{
    struct Config
    {
        mixin StandardEditorConfigFields;
    }

    Config config1;
    Config config2;
    config2.pattern = "test.d";
    config2.end_of_line = EOL.crlf;
    assert(config1.end_of_line != config2.end_of_line);
    config1.merge(config2, "a/b/test.d");
    assert(config1.end_of_line == config2.end_of_line);
}

/**
 * Loads the EditorConfig configuration for the file at the given path.
 * `.editorconfig` files are searched in the file's directory and its ancestors,
 * stopping at the first file with `root = true`.
 *
 * Section patterns containing a slash are matched against the path of the file
 * relative to the directory containing the `.editorconfig` file; patterns
 * without a slash are matched against the file's base name.
 *
 * Params:
 *     path = the path to the file
 * Returns:
 *     The configuration for the file at the given path
 */
EC getConfigFor(EC)(string path)
{
    import std.path : pathSplitter, buildPath, absolutePath;
    import std.algorithm : reverse, map, filter;
    import std.array : array;
    import std.file : isDir;

    EC result;
    EC[][] configs;
    string[] matchPaths;
    immutable expanded = absolutePath(path);
    immutable bool id = isDir(expanded);
    string[] pathParts = cast(string[]) pathSplitter(expanded).array();

    for (size_t i = pathParts.length; i > 1; i--)
    {
        EC[] sections = parseConfig!EC(buildPath(pathParts[0 .. i]));
        if (sections.length)
        {
            configs ~= sections;
            // Path that the section patterns of this file are matched against:
            // relative to the directory containing the .editorconfig file.
            matchPaths ~= id ? "dummy.d" : buildPath(pathParts[i .. $]);
        }
        if (!sections.map!(a => a.root)
                .filter!(a => a == OptionalBoolean.t)
                .empty)
            break;
    }
    reverse(configs);
    reverse(matchPaths);
    foreach (idx, sections; configs)
        foreach (section; sections)
            result.merge(section, matchPaths[idx]);
    return result;
}

unittest
{
    import std.conv : to;
    import std.file : exists, mkdirRecurse, rmdirRecurse, tempDir, write;
    import std.path : buildPath;
    import std.process : thisProcessID;

    static struct Config
    {
        mixin StandardEditorConfigFields;
    }

    immutable root = buildPath(tempDir(), "dfmt_editorconfig_test_" ~ thisProcessID().to!string);
    mkdirRecurse(buildPath(root, "sub"));
    scope (exit)
    {
        if (root.exists)
            rmdirRecurse(root);
    }

    immutable nestedFile = buildPath(root, "sub", "test.d");
    immutable rootFile = buildPath(root, "test.d");
    immutable rootConfig = buildPath(root, ".editorconfig");
    write(nestedFile, "");
    write(rootFile, "");

    // A pattern containing a slash is matched against the path relative to
    // the directory containing the .editorconfig file.
    write(rootConfig, "[sub/**.d]\nroot = true\nindent_size = 8\n");
    assert(getConfigFor!Config(nestedFile).indent_size == 8);
    assert(getConfigFor!Config(rootFile).indent_size == -1);

    // A leading slash anchors the pattern to the config directory.
    write(rootConfig, "[/test.d]\nroot = true\nindent_size = 2\n");
    assert(getConfigFor!Config(rootFile).indent_size == 2);
    assert(getConfigFor!Config(nestedFile).indent_size == -1);

    // A pattern without a slash is matched against the base name at any depth.
    write(rootConfig, "[*.d]\nroot = true\nindent_size = 4\n");
    assert(getConfigFor!Config(nestedFile).indent_size == 4);
    assert(getConfigFor!Config(rootFile).indent_size == 4);
}

private EC[] parseConfig(EC)(string dir)
{
    import std.stdio : File;
    import std.file : exists;
    import std.path : buildPath;
    import std.regex : matchAll;
    import std.conv : to;
    import std.uni : toLower;

    EC section;
    EC[] sections;
    immutable string path = buildPath(dir, ".editorconfig");
    if (!exists(path))
        return sections;

    File f = File(path);
    foreach (line; f.byLine())
    {
        auto l = line.idup;
        auto headerMatch = l.matchAll(headerRe);
        if (headerMatch)
        {
            sections ~= section;
            section = EC.init;
            auto c = headerMatch.captures;
            c.popFront();
            section.pattern = c.front();
        }
        else
        {
            auto propertyMatch = l.matchAll(propertyRe);
            if (propertyMatch)
            {
                auto c = propertyMatch.captures;
                c.popFront();
                immutable string propertyName = c.front();
                c.popFront();
                immutable string propertyValue = toLower(c.front());
                foreach (F; FieldNameTuple!EC)
                {
                    enum configDot = "section." ~ F;
                    alias FieldType = typeof(mixin(configDot));
                    if (F == propertyName)
                    {
                        static if (is(FieldType == OptionalBoolean))
                            mixin(configDot) = propertyValue == "true" ? OptionalBoolean.t
                                : OptionalBoolean.f;
                        else
                                    mixin(configDot) = to!(FieldType)(propertyValue);
                    }
                }
            }
        }
    }
    sections ~= section;
    return sections;
}
