//
//  CSSSyntaxGrammar+Values.swift
//  Unwrap
//

extension CSSSyntaxGrammar {
    static let pseudoClasses: Set<String> = [
        "active", "any-link", "autofill", "checked", "default", "defined", "dir", "disabled", "empty", "enabled",
        "first-child", "first-of-type", "focus", "focus-visible", "focus-within", "fullscreen", "has", "host", "hover",
        "in-range", "indeterminate", "invalid", "is", "lang", "last-child", "last-of-type", "link", "modal", "not",
        "nth-child", "nth-last-child", "nth-last-of-type", "nth-of-type", "only-child", "only-of-type", "open",
        "optional", "out-of-range", "placeholder-shown", "read-only", "read-write", "required", "root", "scope",
        "target", "user-invalid", "user-valid", "valid", "visited", "where"
    ]

    static let values: Set<String> = [
        "inherit", "initial", "revert", "revert-layer", "unset",
        "all", "auto", "default", "none", "normal", "hidden", "visible", "scroll", "clip", "collapse",
        "block", "inline", "inline-block", "inline-flex", "inline-grid", "flex", "grid", "contents", "flow-root",
        "table", "table-cell", "list-item", "subgrid", "min-content", "max-content", "fit-content",
        "relative", "absolute", "fixed", "static", "sticky", "pointer", "crosshair", "move", "grab", "not-allowed",
        "top", "bottom", "left", "right", "center", "start", "end", "stretch", "baseline", "flex-start", "flex-end",
        "space-around", "space-between", "space-evenly", "row", "column", "row-reverse", "column-reverse", "wrap", "nowrap",
        "solid", "dashed", "dotted", "double", "groove", "ridge", "inset", "outset", "border-box", "content-box",
        "contain", "cover", "repeat", "no-repeat", "repeat-x", "repeat-y", "round", "circle", "ellipse",
        "bold", "italic", "oblique", "serif", "sans-serif", "monospace", "system-ui", "cursive", "fantasy",
        "underline", "line-through", "uppercase", "lowercase", "capitalize", "ellipsis", "pre", "pre-wrap", "break-word",
        "linear", "ease", "ease-in", "ease-out", "ease-in-out", "infinite", "alternate", "forwards", "backwards", "both",
        "dark", "light", "reduce", "no-preference", "portrait", "landscape",
        "srgb", "srgb-linear", "display-p3", "a98-rgb", "prophoto-rgb", "rec2020", "lab", "lch", "oklab", "oklch",
        "xyz", "xyz-d50", "xyz-d65", "hsl", "hwb",

        // Named colors.
        "transparent", "currentcolor", "aliceblue", "antiquewhite", "aqua", "aquamarine", "azure", "beige", "bisque",
        "black", "blanchedalmond", "blue", "blueviolet", "brown", "burlywood", "cadetblue", "chartreuse", "chocolate",
        "coral", "cornflowerblue", "cornsilk", "crimson", "cyan", "darkblue", "darkcyan", "darkgoldenrod", "darkgray",
        "darkgreen", "darkgrey", "darkkhaki", "darkmagenta", "darkolivegreen", "darkorange", "darkorchid", "darkred",
        "darksalmon", "darkseagreen", "darkslateblue", "darkslategray", "darkslategrey", "darkturquoise", "darkviolet",
        "deeppink", "deepskyblue", "dimgray", "dimgrey", "dodgerblue", "firebrick", "floralwhite", "forestgreen",
        "fuchsia", "gainsboro", "ghostwhite", "gold", "goldenrod", "gray", "green", "greenyellow", "grey", "honeydew",
        "hotpink", "indianred", "indigo", "ivory", "khaki", "lavender", "lavenderblush", "lawngreen", "lemonchiffon",
        "lightblue", "lightcoral", "lightcyan", "lightgoldenrodyellow", "lightgray", "lightgreen", "lightgrey", "lightpink",
        "lightsalmon", "lightseagreen", "lightskyblue", "lightslategray", "lightslategrey", "lightsteelblue", "lightyellow",
        "lime", "limegreen", "linen", "magenta", "maroon", "mediumaquamarine", "mediumblue", "mediumorchid", "mediumpurple",
        "mediumseagreen", "mediumslateblue", "mediumspringgreen", "mediumturquoise", "mediumvioletred", "midnightblue",
        "mintcream", "mistyrose", "moccasin", "navajowhite", "navy", "oldlace", "olive", "olivedrab", "orange", "orangered",
        "orchid", "palegoldenrod", "palegreen", "paleturquoise", "palevioletred", "papayawhip", "peachpuff", "peru", "pink",
        "plum", "powderblue", "purple", "rebeccapurple", "red", "rosybrown", "royalblue", "saddlebrown", "salmon",
        "sandybrown", "seagreen", "seashell", "sienna", "silver", "skyblue", "slateblue", "slategray", "slategrey", "snow",
        "springgreen", "steelblue", "tan", "teal", "thistle", "tomato", "turquoise", "violet", "wheat", "white",
        "whitesmoke", "yellow", "yellowgreen"
    ]
}
