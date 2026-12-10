.pragma library

// Shared look: each knowledge area gets a colour and an icon from the
// theme's palette, so subjects are easy to tell apart and still follow
// whatever Omarchy theme is active.

const areas = {
    "Foundations":              { tint: "blue",    glyph: "" },   // microchip
    "Networking":               { tint: "cyan",    glyph: "" },   // network-wired
    "Identity & Access":        { tint: "magenta", glyph: "" },   // key
    "Endpoint & Hardening":     { tint: "green",   glyph: "" },   // shield-halved
    "Cryptography":             { tint: "yellow",  glyph: "" },   // lock
    "Cloud":                    { tint: "blue",    glyph: "" },   // cloud
    "Logging & Detection":      { tint: "orange",  glyph: "" },   // newspaper
    "Vulnerability & Testing":  { tint: "red",     glyph: "" },   // bug
    "Application Security":     { tint: "magenta", glyph: "" },   // code
    "Resilience":               { tint: "green",   glyph: "" },   // recycle
    "Work Tools & Integration": { tint: "cyan",    glyph: "" },   // link
    "Data & Privacy":           { tint: "yellow",  glyph: "" },   // database
    "Assurance Craft":          { tint: "orange",  glyph: "" },   // clipboard-check
    "Other":                    { tint: "blue",    glyph: "" }    // book
}

function area(name) { return areas[name] || areas["Other"] }
function tint(theme, name) { return theme[area(name).tint] }
function glyph(name) { return area(name).glyph }

// A soft fill of a colour over the page background, for tinted chips and
// icon wells that work on light and dark themes alike.
function wash(theme, color, strength) {
    return Qt.tint(theme.background, Qt.alpha(color, strength === undefined ? 0.14 : strength))
}
