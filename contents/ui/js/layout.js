.pragma library

// Order of the sections on the tabs that can be rearranged. The ids are fixed; the
// user's saved order is a JSON array of ids in the config ("dashboardLayout" and
// "reportsLayout").

var DASHBOARD_ORDER = ["screen", "goal", "timers", "categories", "hours", "top", "calendar"]
var REPORTS_ORDER = ["summary", "screen", "categories", "chart", "apps"]

// The saved order made complete and valid: unknown ids (a section that was removed,
// like the old "now") and repeats are dropped, and sections the saved order does not
// know (added by a newer version) go to the end.
function mergeOrder(saved, defaults) {
    var base = defaults || DASHBOARD_ORDER
    var list = []
    try {
        list = typeof saved === "string" ? (saved === "" ? [] : JSON.parse(saved)) : (saved || [])
    } catch (e) {
        list = []
    }
    if (!Array.isArray(list)) {
        list = []
    }
    var out = []
    for (var i = 0; i < list.length; i++) {
        if (base.indexOf(list[i]) >= 0 && out.indexOf(list[i]) < 0) {
            out.push(list[i])
        }
    }
    for (var j = 0; j < base.length; j++) {
        if (out.indexOf(base[j]) < 0) {
            out.push(base[j])
        }
    }
    return out
}

// A copy of `order` with the item at `from` moved to `to`.
function move(order, from, to) {
    var out = order.slice()
    if (from < 0 || from >= out.length || to < 0 || to >= out.length || from === to) {
        return out
    }
    out.splice(to, 0, out.splice(from, 1)[0])
    return out
}

// What is saved: nothing at all for the default order.
function serialize(order, defaults) {
    var base = defaults || DASHBOARD_ORDER
    return order.join("|") === base.join("|") ? "" : JSON.stringify(order)
}
