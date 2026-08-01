//
// Updater.js
//
// Checks Bitbucket for a newer released version of the widget. No git
// dependency: reads metadata.json straight from the repo's default branch
// via Bitbucket's REST API, and (for installing) points at the matching
// .plasmoid package that's committed under releases/.
//

const REPO_OWNER = "carvsdriver";
const REPO_SLUG  = "pihole-stats-widget-plasma6";
const BRANCH     = "master";

const METADATA_URL =
    "https://api.bitbucket.org/2.0/repositories/" + REPO_OWNER + "/" + REPO_SLUG +
    "/src/" + BRANCH + "/metadata.json";

const VERSION_RE = /^[0-9]+\.[0-9]+\.[0-9]+[a-zA-Z]?$/;
const HASH_RE = /^[0-9a-f]{64}$/i;

function isValidVersion(v) {
    return typeof v === "string" && VERSION_RE.test(v);
}

// Every value below ends up interpolated into a shell command string run by
// the "executable" data engine, so anything that isn't a strict hex sha256
// must be rejected before it gets anywhere near that command.
function isValidHash(h) {
    return typeof h === "string" && HASH_RE.test(h);
}

// Splits a version like "1.2.10b" into { parts: [1, 2, 10], suffix: "b" }.
function parseVersion(v) {
    const m = v.match(/^([0-9]+)\.([0-9]+)\.([0-9]+)([a-zA-Z]?)$/);
    if (!m) return null;
    return {
        parts: [parseInt(m[1], 10), parseInt(m[2], 10), parseInt(m[3], 10)],
        suffix: m[4] || ""
    };
}

// Returns 1 if a > b, -1 if a < b, 0 if equal. Both must be valid versions.
function compareVersions(a, b) {
    const va = parseVersion(a), vb = parseVersion(b);
    for (let i = 0; i < 3; i++) {
        if (va.parts[i] !== vb.parts[i]) return va.parts[i] > vb.parts[i] ? 1 : -1;
    }
    if (va.suffix !== vb.suffix) return va.suffix > vb.suffix ? 1 : -1;
    return 0;
}

// URL of the packaged .plasmoid checked into releases/ for a given version.
// Returns null for anything that doesn't look like a version we published,
// since this string ends up embedded in a shell command.
function packageDownloadUrl(version) {
    if (!isValidVersion(version)) return null;
    return "https://bitbucket.org/" + REPO_OWNER + "/" + REPO_SLUG + "/raw/" + BRANCH +
           "/releases/pihole-widget-kde-" + version + ".plasmoid";
}

// URL of the sha256 checksum file published alongside each release package.
function checksumDownloadUrl(version) {
    if (!isValidVersion(version)) return null;
    return "https://bitbucket.org/" + REPO_OWNER + "/" + REPO_SLUG + "/raw/" + BRANCH +
           "/releases/pihole-widget-kde-" + version + ".plasmoid.sha256";
}

// Fetches the published sha256 for a release package. Installation must not
// proceed without a verified hash, so any failure here is reported as such
// rather than silently allowing an unverified install.
function fetchChecksum(version, callback) {
    const url = checksumDownloadUrl(version);
    if (!url) { callback({ ok: false, error: "Invalid version" }); return; }

    const xhr = new XMLHttpRequest();
    xhr.open("GET", url, true);
    xhr.onreadystatechange = () => {
        if (xhr.readyState !== XMLHttpRequest.DONE) return;

        if (xhr.status !== 200) {
            callback({ ok: false, error: "Could not fetch checksum (HTTP " + xhr.status + ")" });
            return;
        }

        const hash = (xhr.responseText || "").trim().split(/\s+/)[0].toLowerCase();
        if (!isValidHash(hash)) {
            callback({ ok: false, error: "Unexpected checksum format" });
            return;
        }
        callback({ ok: true, sha256: hash });
    };
    xhr.send();
}

// Builds the shell command (run via the "executable" data engine) that
// downloads the release package to a securely-created temp file, verifies
// its sha256 against expectedHash, and only then hands it to kpackagetool6.
//
// url and expectedHash are both validated before being interpolated: url can
// only come from packageDownloadUrl() (which itself only accepts a version
// matching VERSION_RE), and expectedHash must pass isValidHash() here.
//
// Exit codes: 65 = no sha256sum available, 127 = no curl/wget available,
// 66 = downloaded file failed the checksum check, anything else is
// kpackagetool6's own exit status.
function buildInstallCommand(url, expectedHash) {
    if (!isValidHash(expectedHash)) return null;

    return (
        "set -e; " +
        "command -v sha256sum >/dev/null 2>&1 || exit 65; " +
        "if command -v curl >/dev/null 2>&1; then downloader='curl -fsSL -o'; " +
        "elif command -v wget >/dev/null 2>&1; then downloader='wget -q -O'; " +
        "else exit 127; fi; " +
        "tmp=$(mktemp /tmp/pihole-widget-kde-update.XXXXXX.plasmoid); " +
        "trap 'rm -f \"$tmp\"' EXIT; " +
        "$downloader \"$tmp\" '" + url + "'; " +
        "actual=$(sha256sum \"$tmp\" | cut -d' ' -f1); " +
        "[ \"$actual\" = \"" + expectedHash + "\" ] || exit 66; " +
        "kpackagetool6 --type Plasma/Applet --upgrade \"$tmp\""
    );
}

// Fetches metadata.json from the repo's default branch and reports whether a
// newer version is available compared to localVersion.
function checkForUpdate(localVersion, callback) {
    const xhr = new XMLHttpRequest();
    xhr.open("GET", METADATA_URL, true);
    xhr.onreadystatechange = () => {
        if (xhr.readyState !== XMLHttpRequest.DONE) return;

        if (xhr.status !== 200) {
            callback({ ok: false, error: "Could not reach Bitbucket (HTTP " + xhr.status + ")" });
            return;
        }

        let parsed = null;
        try { parsed = JSON.parse(xhr.responseText); } catch (_) { }

        const remoteVersion = parsed && parsed.KPlugin && parsed.KPlugin.Version;
        if (!isValidVersion(remoteVersion)) {
            callback({ ok: false, error: "Unexpected response from Bitbucket" });
            return;
        }

        if (!isValidVersion(localVersion)) {
            callback({ ok: false, error: "Could not determine the installed version" });
            return;
        }

        callback({
            ok: true,
            remoteVersion,
            localVersion,
            hasUpdate: compareVersions(remoteVersion, localVersion) > 0
        });
    };
    xhr.send();
}

var Updater = {
    isValidVersion,
    isValidHash,
    compareVersions,
    packageDownloadUrl,
    checksumDownloadUrl,
    fetchChecksum,
    buildInstallCommand,
    checkForUpdate
};
