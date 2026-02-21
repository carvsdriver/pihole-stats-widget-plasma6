function httpPost(url, body, callback) {
    const xhr = new XMLHttpRequest();
    xhr.open("POST", url, true);

    xhr.setRequestHeader("Content-Type", "application/json");
    xhr.setRequestHeader("Accept", "application/json");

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

function listSessions(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/auth/sessions", sid, csrf, xhr => {
        let parsed = null;

        try { parsed = JSON.parse(xhr.responseText); } catch (_) { }

        callback({
            ok: xhr.status === 200 && parsed && parsed.sessions,
            status: xhr.status,
            sessions: parsed ? parsed.sessions : []
        });
    });
}

function deleteSession(apiBase, sid, csrf, callback) {
    const url = apiBase + "/auth/session/" + sid;

    httpDelete(url, sid, csrf, xhr => {
        callback(xhr.status === 200);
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
// --- Stats & History ---
//
function getSummary(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/summary", sid, csrf, xhr => {
        try { callback(JSON.parse(xhr.responseText)); }
        catch (_) { callback({ ERR: "Invalid JSON", raw: xhr.responseText }); }
    });
}

function getHistory(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/history", sid, csrf, xhr => {
        try { callback(JSON.parse(xhr.responseText)); }
        catch (_) { callback({ ERR: "Invalid JSON", raw: xhr.responseText }); }
    });
}

function getQueryTypes(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/query_types", sid, csrf, xhr => {
        try { callback(JSON.parse(xhr.responseText)); }
        catch (_) { callback({ ERR: "Invalid JSON", raw: xhr.responseText }); }
    });
}

function getUpstreams(apiBase, sid, csrf, callback) {
    httpGet(apiBase + "/stats/upstreams", sid, csrf, xhr => {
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

var PiHoleClient = {
    login,
    listSessions,
    deleteSession,
    testConnection,
    getSummary,
    getHistory,
    getQueryTypes,
    getUpstreams,
    getClientHistory
};