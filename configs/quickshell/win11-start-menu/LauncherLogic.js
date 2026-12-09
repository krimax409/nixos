const enKeys = "`qwertyuiop[]asdfghjkl;'zxcvbnm,.";
const ruKeys = "ёйцукенгшщзхъфывапролджэячсмитьбю";

function normalize(text) {
    return String(text || "").toLowerCase().trim().replace(/\s+/g, " ");
}

function indexApplications(entries) {
    return Array.from(entries).filter(entry => entry && !entry.noDisplay).map(entry => {
        const name = entry.name || entry.id;
        const nameKey = normalize(name);
        return {
            entry,
            id: entry.id,
            name,
            nameKey,
            nameWords: nameKey.split(/[\s._\/()–—-]+/),
            metadata: [entry.id, entry.genericName, ...(entry.keywords || []), ...(entry.categories || [])].map(normalize)
        };
    }).sort((a, b) => a.nameKey.localeCompare(b.nameKey) || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
}

function alternateLayout(text) {
    const hasLatin = /[a-z]/.test(text);
    const hasCyrillic = /[а-яё]/.test(text);
    if (hasLatin === hasCyrillic) return "";
    const from = hasLatin ? enKeys : ruKeys;
    const to = hasLatin ? ruKeys : enKeys;
    let translated = "";
    for (const ch of text) {
        const index = from.indexOf(ch);
        if (index >= 0) translated += to[index];
        else if (/[0-9 _+\-]/.test(ch)) translated += ch;
        else return "";
    }
    return translated;
}

function matchScore(row, needle) {
    if (row.nameKey === needle) return 0;
    if (row.nameKey.startsWith(needle) || row.nameWords.some(word => word.startsWith(needle))) return 1;
    if (row.nameKey.includes(needle)) return 2;
    if (row.metadata.some(field => field.includes(needle))) return 3;
    return -1;
}

function search(rows, text) {
    const needle = normalize(text);
    if (!needle) return [];
    const alternate = alternateLayout(needle);
    const groups = [[], [], [], [], [], [], [], []];
    for (const row of rows) {
        const literal = matchScore(row, needle);
        const corrected = literal < 0 && alternate ? matchScore(row, alternate) : -1;
        const score = literal >= 0 ? literal : corrected >= 0 ? 4 + corrected : -1;
        if (score >= 0) groups[score].push(row);
    }
    return [].concat(...groups);
}

function distinctIds(values) {
    return Array.from(new Set(Array.isArray(values) ? values.filter(id => typeof id === "string" && id.length > 0) : []));
}

function decodeState(text, defaultPins) {
    try {
        const state = JSON.parse(text);
        if (state && state.version === 2 && Array.isArray(state.pinned)) {
            return { pinned: distinctIds(state.pinned), recent: distinctIds(state.recent).slice(0, 8) };
        }
    } catch (_) {
    }
    return { pinned: distinctIds(defaultPins), recent: [] };
}

function reorderPins(pins, visibleIds, fromId, toIndex) {
    const fromIndex = visibleIds.indexOf(fromId);
    if (fromIndex < 0 || !Number.isInteger(toIndex) || toIndex < 0 || toIndex >= visibleIds.length || toIndex === fromIndex) return pins;
    const ordered = visibleIds.slice();
    ordered.splice(fromIndex, 1);
    ordered.splice(toIndex, 0, fromId);
    const visible = new Set(visibleIds);
    let i = 0;
    return pins.map(id => visible.has(id) ? ordered[i++] : id);
}

function recordRecent(recent, id) {
    return distinctIds([id, ...recent]).slice(0, 8);
}

// Запуск в отдельном systemd scope, а не внутри cgroup quickshell.service:
// перезапуск меню не должен убивать запущенные из него приложения. Имя scope
// следует XDG-соглашению app-<desktop-id>-<random>.scope, чтобы работали
// drop-in'ы вида app-<desktop-id>-.scope.d (см. modules/home/electron-limits.nix).
function escapeUnitPart(text) {
    let out = "";
    for (const ch of String(text || "app")) {
        if (/[A-Za-z0-9:_.]/.test(ch)) out += ch;
        else for (const byte of unescape(encodeURIComponent(ch))) out += "\\x" + byte.charCodeAt(0).toString(16).padStart(2, "0");
    }
    return out.startsWith(".") ? "\\x2e" + out.slice(1) : out;
}

function scopedCommand(id, command, suffix) {
    const unit = "app-" + escapeUnitPart(id) + "-" + suffix + ".scope";
    return ["systemd-run", "--user", "--scope", "--quiet", "--collect",
        "--slice=app-graphical.slice", "--unit=" + unit, "--"].concat(Array.from(command, String));
}
