.import "PiHoleClient.js" as Api
.import "SessionManager.js" as Session

var lastHistoryTimestamp = 0
var lastClientHistoryTimestamp = 0

// Set when a new Pi-hole window is detected; the new bar is pushed on the
// next 1-minute refresh so it has actual data instead of being empty.
var queryNewBarPending  = false
var clientNewBarPending = false

var streams = {
    // --- Query streams ---
    queryCompact: {
        bucketSize: 1,
        maxBuckets: 6,
        buckets: [],
        currentBucket: emptyQueryBucket(),
        currentCount: 0
    },

    queryFull: {
        bucketSize: 1,
        maxBuckets: 144,
        buckets: [],
        currentBucket: emptyQueryBucket(),
        currentCount: 0
    },

    // --- Client streams ---
    // Each bucket is a flat map: { "192.168.x.x": totalQueryCount, ... }
    clientCompact: {
        bucketSize: 1,
        maxBuckets: 6,
        buckets: [],
        currentBucket: emptyClientBucket(),
        currentCount: 0
    },

    clientFull: {
        bucketSize: 1,
        maxBuckets: 144,
        buckets: [],
        currentBucket: emptyClientBucket(),
        currentCount: 0
    }
}

//
// --- Query bucket helpers ---
//

function emptyQueryBucket() {
    return { forwarded: 0, cached: 0, blocked: 0, other: 0 }
}

function addSampleToBucket(bucket, sample) {
    bucket.forwarded += sample.forwarded || 0
    bucket.cached += sample.cached || 0
    bucket.blocked += sample.blocked || 0

    const known = (sample.forwarded || 0) +
                  (sample.cached || 0) +
                  (sample.blocked || 0)

    bucket.other += Math.max((sample.total || 0) - known, 0)
}

function bucketFromSample(sample) {
    const b = emptyQueryBucket()
    addSampleToBucket(b, sample)
    return b
}

function updateBucketStream(stream, sample, minute) {
    addSampleToBucket(stream.currentBucket, sample)
    stream.currentCount++

    const boundary = (minute % stream.bucketSize === 0)

    if (stream.currentCount >= stream.bucketSize || boundary) {
        stream.buckets.push(stream.currentBucket)

        if (stream.buckets.length > stream.maxBuckets)
            stream.buckets.shift()

        stream.currentBucket = emptyQueryBucket()
        stream.currentCount = 0
    }
}

//
// --- Client bucket helpers ---
//

function emptyClientBucket() {
    return {}   // { "192.168.x.x": queryCount, ... } populated dynamically
}

// sampleData is the history entry's .data map: { "ip": count, ... }
function addClientSampleToBucket(bucket, sampleData) {
    for (const client in sampleData) {
        bucket[client] = (bucket[client] || 0) + (sampleData[client] || 0)
    }
}

function clientBucketFromSample(sampleData) {
    const b = emptyClientBucket()
    addClientSampleToBucket(b, sampleData)
    return b
}

function updateClientBucketStream(stream, sampleData, minute) {
    addClientSampleToBucket(stream.currentBucket, sampleData)
    stream.currentCount++

    const boundary = (minute % stream.bucketSize === 0)

    if (stream.currentCount >= stream.bucketSize || boundary) {
        stream.buckets.push(stream.currentBucket)

        if (stream.buckets.length > stream.maxBuckets)
            stream.buckets.shift()

        stream.currentBucket = emptyClientBucket()
        stream.currentCount  = 0
    }
}

//
// --- API loaders ---
//

function loadQueryHistory(callback) {
    if (!Session.isSessionValid()) {
        console.log("[DataModel] Session invalid → waiting")
        return
    }

    Api.PiHoleClient.getHistory(
        Session.getApiUrl(),
        Session.getSid(),
        Session.getCsrf(),
        data => {
            // Network error or unparseable response
            if (!data || data.ERR) {
                console.log("[DataModel] Network/parse error in loadQueryHistory():",
                            data ? data.ERR : "null response")
                Session.setError("error", "network_error")
                Session.invalidateSession()
                return
            }

            // Pi-hole returned an error object (e.g. 401 unauthorized)
            if (data.error && data.error.key) {
                console.log("[DataModel] API error:", data.error.key)
                Session.invalidateSession()
                return
            }
            callback(data.history || [])
        }
    )
}

//
// Always calls callback(ok, clients, history) so callers can rely on it
// being called even on network failure and can still emit onUpdate.
//
function loadClientHistory(callback) {
    if (!Session.isSessionValid()) {
        console.log("[DataModel] Session invalid, skipping client history")
        callback(false, {}, [])
        return
    }

    Api.PiHoleClient.getClientHistory(
        Session.getApiUrl(),
        Session.getSid(),
        Session.getCsrf(),
        result => {
            if (!result.ok) {
                console.log("[DataModel] Client history error:",
                            result.error || result.status)
                callback(false, {}, [])
                return
            }

            callback(true, result.clients || {}, result.history || [])
        }
    )
}

//
// --- Initial load ---
// Loads /history then /history/clients sequentially, resets all
// streams, and calls onUpdate once with the combined result.
//

function loadInitial(onUpdate) {
    console.log("[DataModel] Loading full history")

    loadQueryHistory(history => {
        if (!history || history.length === 0) {
            return
        }

        history.sort((a, b) => a.timestamp - b.timestamp)

        // Reset all streams using the correct empty bucket per type
        for (let key in streams) {
            streams[key].buckets = []
            streams[key].currentBucket = key.startsWith("client")
                ? emptyClientBucket()
                : emptyQueryBucket()
            streams[key].currentCount = 0
        }
        queryNewBarPending  = false
        clientNewBarPending = false

        for (let i = 0; i < history.length; i++) {
            const sample = history[i]
            const minute = new Date(sample.timestamp * 1000).getMinutes()

            updateBucketStream(streams.queryCompact, sample, minute)
            updateBucketStream(streams.queryFull, sample, minute)
        }

        if (history.length > 0)
            lastHistoryTimestamp = history[history.length - 1].timestamp

        // Chain: load client history after query history is processed.
        // onUpdate is always called from inside this callback.
        loadClientHistory((ok, _clients, clientHistory) => {
            if (ok && clientHistory.length > 0) {
                clientHistory.sort((a, b) => a.timestamp - b.timestamp)

                for (let i = 0; i < clientHistory.length; i++) {
                    const entry  = clientHistory[i]
                    const minute = new Date(entry.timestamp * 1000).getMinutes()

                    updateClientBucketStream(streams.clientCompact, entry.data || {}, minute)
                    updateClientBucketStream(streams.clientFull,    entry.data || {}, minute)
                }

                lastClientHistoryTimestamp =
                    clientHistory[clientHistory.length - 1].timestamp
            }

            onUpdate({
                queryBucketsCompact:  streams.queryCompact.buckets.slice(),
                queryBucketsFull:     streams.queryFull.buckets.slice(),
                clientBucketsCompact: streams.clientCompact.buckets.slice(),
                clientBucketsFull:    streams.clientFull.buckets.slice()
            })
        })
    })
}

//
// --- Incremental refresh (called every minute) ---
// Refreshes /history then /history/clients with the same
// update-in-place vs append logic used for query streams.
//

function refreshIncremental(onUpdate) {
    loadQueryHistory(history => {
        if (!history || history.length === 0) {
            return
        }

        const sample = history[history.length - 1]
        const bucket = bucketFromSample(sample)

        if (sample.timestamp === lastHistoryTimestamp) {
            if (queryNewBarPending) {
                // One minute after the boundary: push the new bar now that
                // it has real data instead of being empty.
                streams.queryCompact.buckets.push(bucket)
                if (streams.queryCompact.buckets.length > streams.queryCompact.maxBuckets)
                    streams.queryCompact.buckets.shift()
                streams.queryFull.buckets.push(bucket)
                if (streams.queryFull.buckets.length > streams.queryFull.maxBuckets)
                    streams.queryFull.buckets.shift()
                queryNewBarPending = false
            } else {
                // Normal same-minute: update last bar in-place.
                if (streams.queryCompact.buckets.length > 0)
                    streams.queryCompact.buckets[streams.queryCompact.buckets.length - 1] = bucket
                if (streams.queryFull.buckets.length > 0)
                    streams.queryFull.buckets[streams.queryFull.buckets.length - 1] = bucket
            }
        } else {
            // New Pi-hole window detected: don't push yet, wait one refresh.
            lastHistoryTimestamp = sample.timestamp
            queryNewBarPending = true
        }
        onUpdate({
            queryBucketsCompact: streams.queryCompact.buckets.slice(),
            queryBucketsFull: streams.queryFull.buckets.slice()
        })
    })

    loadClientHistory((ok, _clients, clientHistory) => {
        if (ok && clientHistory.length > 0) {
            const entry       = clientHistory[clientHistory.length - 1]
            const clientBucket = clientBucketFromSample(entry.data || {})

            if (entry.timestamp === lastClientHistoryTimestamp) {
                if (clientNewBarPending) {
                    streams.clientCompact.buckets.push(clientBucket)
                    if (streams.clientCompact.buckets.length > streams.clientCompact.maxBuckets)
                        streams.clientCompact.buckets.shift()
                    streams.clientFull.buckets.push(clientBucket)
                    if (streams.clientFull.buckets.length > streams.clientFull.maxBuckets)
                        streams.clientFull.buckets.shift()
                    clientNewBarPending = false
                } else {
                    if (streams.clientCompact.buckets.length > 0)
                        streams.clientCompact.buckets[streams.clientCompact.buckets.length - 1] = clientBucket
                    if (streams.clientFull.buckets.length > 0)
                        streams.clientFull.buckets[streams.clientFull.buckets.length - 1] = clientBucket
                }
            } else {
                lastClientHistoryTimestamp = entry.timestamp
                clientNewBarPending = true
            }
        }

        onUpdate({
            clientBucketsCompact: streams.clientCompact.buckets.slice(),
            clientBucketsFull: streams.clientFull.buckets.slice()
        })
    })
}

//
// --- DNS Blocking Control ---
//

function getDnsBlocking(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getDnsBlocking(
        Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

// enabled: true = re-enable, false = disable
// timer:   seconds to auto-re-enable (0 or null = permanent)
function setDnsBlocking(enabled, timer, callback) {
    if (!Session.isSessionValid()) { callback(false); return }
    const body = enabled
        ? { blocking: true }
        : { blocking: false, timer: timer || 0 }
    Api.PiHoleClient.dnsBlockControl(
        Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback, body)
}

//
// --- Session setup (forwarded to SessionManager) ---
// Engine.qml must call these through DataModel so they reach
// the same SessionManager instance that startSession/loadHistory use.
//
function getSummary(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getSummary(Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

function getSystemInfo(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getSystemInfo(Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

function getTopBlockedDomains(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getTopBlockedDomains(Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

function getQueryTypes(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getQueryTypes(Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

function getUpstreams(callback) {
    if (!Session.isSessionValid()) { callback({ ok: false }); return }
    Api.PiHoleClient.getUpstreams(Session.getApiUrl(), Session.getSid(), Session.getCsrf(), callback)
}

function setPlasmoid(p) { Session.setPlasmoid(p) }
function setRootItem(r) { Session.setRootItem(r) }
function setCredentials(url, pass) { Session.setCredentials(url, pass) }
function forceReset() { Session.forceReset() }

function startSession(onReady) {
    Session.start(
        (sid, csrf) => {
            console.log("[DataModel] Login success")
            onReady()
        },
        reason => {
            console.log("[DataModel] Login failed:", reason,
                        "— not starting timers")
        }
    )
}

function msUntilNextMinute() {
    const now = new Date()
    return 60000 - (now.getSeconds() * 1000 + now.getMilliseconds())
}