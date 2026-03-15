//
// PiHoleClient.js
// 
// Client library for interacting with the Pi-hole API, including authentication, session management, and data retrieval.
//


function httpPost(url, body, callback, csrf = null, sid = null) {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", url, true);

    xhr.setRequestHeader("Content-Type", "application/json");
    xhr.setRequestHeader("Accept", "application/json");

    if (csrf) xhr.setRequestHeader("X-CSRF-Token", csrf);
    if (sid) xhr.setRequestHeader("Cookie", "sid=" + sid);

    xhr.onreadystatechange = () => {
        if (xhr.readyState === XMLHttpRequest.DONE)
            callback(xhr);
    };

    xhr.send(JSON.stringify(body));
}

function httpGet(url, sid, csrf, callback) {
    const xhr = new XMLHttpRequest();
    xhr.open("GET", url, true);

    if (csrf) xhr.setRequestHeader("X-CSRF-Token", csrf);
    if (sid) xhr.setRequestHeader("Cookie", "sid=" + sid);

    xhr.setRequestHeader("Accept", "application/json");

    xhr.onreadystatechange = () => {
        if (xhr.readyState === XMLHttpRequest.DONE)
            callback(xhr);
    };

    xhr.send();
}

function httpDelete(url, sid, csrf, callback) {
    const xhr = new XMLHttpRequest();
    xhr.open("DELETE", url, true);

    if (csrf) xhr.setRequestHeader("X-CSRF-Token", csrf);
    if (sid) xhr.setRequestHeader("Cookie", "sid=" + sid);

    xhr.setRequestHeader("Accept", "application/json");

    xhr.onreadystatechange = () => {
        if (xhr.readyState === XMLHttpRequest.DONE)
            callback(xhr);
    };

    xhr.send();
}

//
// --- Auth & Sessions ---
//

function login(apiBase, password, callback) {
    httpPost(apiBase + "/auth", { password }, xhr => {
        let parsed = null;

        try { parsed = JSON.parse(xhr.responseText); }
        catch (_) { }

        const ok =
            xhr.status === 200 &&
            parsed &&
            parsed.session &&
            parsed.session.valid &&
            parsed.session.sid &&
            parsed.session.csrf;

        callback({
            ok,
            status: xhr.status,
            json: parsed,
            sid: ok ? parsed.session.sid : null,
            csrf: ok ? parsed.session.csrf : null,
            error: ok ? null : "Invalid login response"
        });
    });
}

function deleteSession(apiBase, sid, csrf, callback) {
    httpDelete(apiBase + "/auth", sid, csrf, xhr => {
        callback(xhr.status === 204);
    });
}

function testConnection(apiBase, password, callback) {
    login(apiBase, password, result => {
        const status = result.status;

        if (!result.ok) {
            callback({
                ok: false,
                status,
                error: result.error || "Authentication failed",
                message: "Unable to authenticate"
            });
            return;
        }

        const sid = result.sid;
        const csrf = result.csrf;

        deleteSession(apiBase, sid, csrf, deleted => {
            callback({
                ok: true,
                status,
                error: deleted ? null : "Cleanup failed",
                message: deleted
                    ? "Connection successful"
                    : "Connected, but failed to clean up session"
            });
        });
    });
}

//
// --- DNS Blocking Control ---
//
function getDnsBlocking(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/dns/blocking", sid, csrf, xhr => {
        try {
            const parsed = JSON.parse(xhr.responseText)
            callback({ ok: xhr.status === 200, blocking: parsed.blocking === "enabled" })
        } catch (_) { callback({ ok: false }) }
    })
}

function dnsBlockControl(apiBase, sid, csrf, callback, body) {
    httpPost(apiBase + "/dns/blocking", body, xhr => {
        callback(xhr.status === 200)
    }, csrf, sid)
}

//
// --- Stats & History ---
//
function getHistory(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/history", sid, csrf, xhr => {
        try { callback(JSON.parse(xhr.responseText)); }
        catch (_) { callback({ ERR: "Invalid JSON", raw: xhr.responseText }); }
    });
}

function getClientHistory(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/history/clients", sid, csrf, xhr => {
        let parsed = null;

        try { parsed = JSON.parse(xhr.responseText); }
        catch (_) { }

        if (!parsed || !parsed.history) {
            callback({
                ok: false,
                status: xhr.status,
                error: "Invalid response",
                raw: xhr.responseText
            });
            return;
        }

        callback({
            ok: xhr.status === 200,
            status: xhr.status,
            clients: parsed.clients || {},
            history: parsed.history || [],
            took: parsed.took || 0
        });
    });
}

//
// --- Summary Stats & System Info ---
//
function getSummary(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/summary", sid, csrf, xhr => {
        try { callback({ ok: xhr.status === 200, data: JSON.parse(xhr.responseText) }) }
        catch (_) { callback({ ok: false }) }
    })
}

function getSystemInfo(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/info/system", sid, csrf, xhr => {
        try { callback({ ok: xhr.status === 200, data: JSON.parse(xhr.responseText) }) }
        catch (_) { callback({ ok: false }) }
    })
}

function getTopBlockedDomains(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/top_domains?blocked=true&count=3", sid, csrf, xhr => {
        try { callback({ ok: xhr.status === 200, data: JSON.parse(xhr.responseText) }) }
        catch (_) { callback({ ok: false }) }
    })
}

function getQueryTypes(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/query_types", sid, csrf, xhr => {
        try { callback({ ok: xhr.status === 200, data: JSON.parse(xhr.responseText) }) }
        catch (_) { callback({ ok: false }) }
    })
}

function getUpstreams(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/upstreams", sid, csrf, xhr => {
        try { callback({ ok: xhr.status === 200, data: JSON.parse(xhr.responseText) }) }
        catch (_) { callback({ ok: false }) }
    })
}

var PiHoleClient = {
    login,
    deleteSession,
    testConnection,
    getHistory,
    getClientHistory,
    getDnsBlocking,
    dnsBlockControl,
    getSummary,
    getSystemInfo,
    getTopBlockedDomains,
    getQueryTypes,
    getUpstreams
};