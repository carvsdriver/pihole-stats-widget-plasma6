.import "PiHoleClient.js" as Api
.import "SessionManager.js" as Session

var lastHistoryTimestamp = 0

var streams = {
    queryCompact: {
        bucketSize: 1,
        maxBuckets: 6,
        buckets: [],
        currentBucket: emptyBucket(),
        currentCount: 0
    },

    queryFull: {
        bucketSize: 1,
        maxBuckets: 144,
        buckets: [],
        currentBucket: emptyBucket(),
        currentCount: 0
    }

    //clientCompact
    //clientFull
    //queryTypes
    //upstreamServers
}

function emptyBucket() {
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
    const b = emptyBucket()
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

        stream.currentBucket = emptyBucket()
        stream.currentCount = 0
    }
}

function loadHistory(callback) {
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
                console.log("[DataModel] Network/parse error in loadHistory():",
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

function loadInitial(onUpdate) {
    console.log("[DataModel] Loading full history")

    loadHistory(history => {
        if (!history || history.length === 0) {
            console.log("[DataModel] No history returned")
            return
        }

        history.sort((a, b) => a.timestamp - b.timestamp)

        // reset streams
        for (let key in streams) {
            streams[key].buckets = []
            streams[key].currentBucket = emptyBucket()
            streams[key].currentCount = 0
        }

        for (let i = 0; i < history.length; i++) {
            const sample = history[i]
            const minute = new Date(sample.timestamp * 1000).getMinutes()

            updateBucketStream(streams.queryCompact, sample, minute)
            updateBucketStream(streams.queryFull, sample, minute)
        }

        if (history.length > 0)
            lastHistoryTimestamp = history[history.length - 1].timestamp

        onUpdate({
            queryBucketsCompact: streams.queryCompact.buckets.slice(),
            queryBucketsFull: streams.queryFull.buckets.slice()
        })
    })
}

function refreshIncremental(onUpdate) {
    loadHistory(history => {
        if (!history || history.length === 0) {
            console.log("[DataModel] Empty incremental history → keeping existing buckets")
            return
        }

        const sample = history[history.length - 1]
        const bucket = bucketFromSample(sample)

        if (sample.timestamp === lastHistoryTimestamp) {
            console.log("[DataModel] Updating most recent bar in-place")
            if (streams.queryCompact.buckets.length > 0)
                streams.queryCompact.buckets[streams.queryCompact.buckets.length - 1] = bucket
            if (streams.queryFull.buckets.length > 0)
                streams.queryFull.buckets[streams.queryFull.buckets.length - 1] = bucket
        } else {
            console.log("[DataModel] New Pi-hole bucket → appending")
            lastHistoryTimestamp = sample.timestamp
            const minute = new Date(sample.timestamp * 1000).getMinutes()
            updateBucketStream(streams.queryCompact, sample, minute)
            updateBucketStream(streams.queryFull, sample, minute)
        }

        onUpdate({
            queryBucketsCompact: streams.queryCompact.buckets.slice(),
            queryBucketsFull: streams.queryFull.buckets.slice()
        })
    })
}

//
// --- Session setup (forwarded to SessionManager) ---
// Engine.qml must call these through DataModel so they reach
// the same SessionManager instance that startSession/loadHistory use.
//
function setPlasmoid(p) { Session.setPlasmoid(p) }
function setRootItem(r) { Session.setRootItem(r) }
function setCredentials(url, pass) { Session.setCredentials(url, pass) }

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