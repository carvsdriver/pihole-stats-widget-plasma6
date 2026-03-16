.pragma library

// Strips the /api suffix from a Pi-hole API URL and returns the /admin URL.
function adminUrl(apiurl) {
    var base = apiurl || ""
    if (!base) return ""
    base = base.replace(/\/+$/, "")
        .replace(/\/admin\/api\.php$/, "")
        .replace(/\/admin\/api$/, "")
        .replace(/\/api\.php$/, "")
        .replace(/\/api$/, "")
    return base + "/admin"
}

// Formats an integer with thousands separators.
function formatNum(n) {
    var s = Math.round(n).toString()
    return s.replace(/\B(?=(\d{3})+(?!\d))/g, ",")
}

// Formats a CPU load array as "1.00 / 0.50 / 0.25".
function formatLoad(load) {
    if (!load || load.length === 0) return "—"
    var parts = []
    for (var i = 0; i < Math.min(3, load.length); i++)
        parts.push(parseFloat(load[i]).toFixed(2))
    return parts.join(" / ")
}
