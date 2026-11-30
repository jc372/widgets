.pragma library

function cleanOsName(name) {
    var cleaned = typeof name === "string" ? name.trim() : "";
    cleaned = cleaned.replace(/(\S)\s* (GNU\/Linux|Linux)$/i, "$1");
    return cleaned === "" || cleaned === "GNU/Linux" ? "Linux" : cleaned;
}

function wordFor(custom, osName, date, timeFormat) {
    var word = typeof custom === "string" ? custom.trim() : "";
    if (word !== "")
        return word;

    var fmt = typeof timeFormat === "string" && timeFormat !== "" ? timeFormat : "HH:mm";
    return cleanOsName(osName) + " " + Qt.formatTime(date, fmt);
}
