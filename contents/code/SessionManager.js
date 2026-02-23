.import "PiHoleClient.js" as Api

//
// --- State ---
//

var apiUrl = ""
var password = ""

var sid = ""
var csrf = ""

var sessionValid = false
var loginInProgress = false

var lastLoginAttempt = 0
var loginCooldownSeconds = 5

// Retry system
var loginRetryActive = false
var loginRetryCount = 0
var loginRetrySecondsRemaining = 60
var MAX_RETRIES = 10
var retryTimersInitialized = false

var loginRetryTimer = null
var retryCountdownTimer = null

// External callback
var onLoginSuccess = null
var onLoginFailure = null

var plasmoidRef = null
var rootItemRef = null

// Error handling
// CompactView only cares about lastError === "" or "error"
var lastError = ""          // "" or "error"
// FullView will later use this
var lastErrorDetail = ""    // "network_error", "invalid_credentials", "bad_request", "seats_exceeded", etc.

// Update both JS vars and reactive QML properties
function setError(error, detail) {
    lastError = error
    lastErrorDetail = detail
    if (rootItemRef) {
        rootItemRef.lastError = error
        rootItemRef.lastErrorDetail = detail
    }
}

//
// --- Public API ---
//
function getApiUrl() { return apiUrl }

function setCredentials(url, pass) {
    apiUrl   = url  || ""
    password = pass || ""
}

function setPlasmoid(p) {
    plasmoidRef = p
}

function setRootItem(r) {
    rootItemRef = r
}


function start(successCb, failureCb) {
    onLoginSuccess = successCb
    onLoginFailure = failureCb

    if (!retryTimersInitialized)
        setupRetryTimers()

    performLogin(false)
}

function getSid() { return sid }
function getCsrf() { return csrf }
function isSessionValid() { return sessionValid }

function invalidateSession() {
    console.log("[SessionManager] invalidateSession()")

    sessionValid = false
    sid = ""
    csrf = ""

    plasmoidRef.configuration.sessionSid = ""
    plasmoidRef.configuration.sessionCsrf = ""
    plasmoidRef.configuration.sessionCreated = 0

    if (!loginRetryActive) {
        loginRetryActive = true
        loginRetryCount = 0
        loginRetrySecondsRemaining = 60

        if (loginRetryTimer) loginRetryTimer.start()
        if (retryCountdownTimer) retryCountdownTimer.start()
    }
}

//
// Hard reset for credential changes.
// Unlike invalidateSession() this does NOT start the retry timers because
// the caller is expected to immediately call start() with new credentials.
//
function forceReset() {
    console.log("[SessionManager] forceReset()")

    sessionValid    = false
    sid             = ""
    csrf            = ""
    loginInProgress = false
    loginRetryActive = false
    loginRetryCount  = 0

    if (loginRetryTimer)     loginRetryTimer.stop()
    if (retryCountdownTimer) retryCountdownTimer.stop()

    if (plasmoidRef) {
        plasmoidRef.configuration.sessionSid     = ""
        plasmoidRef.configuration.sessionCsrf    = ""
        plasmoidRef.configuration.sessionCreated = 0
    }
}

function isValidUrl(url) {
    return url && (url.startsWith("http://") || url.startsWith("https://"))
}

//
// --- Session Cleanup ---
//

function cleanupSessions(callback) {
    console.log("[SessionManager] cleanupSessions()")

    // If we have a previously stored session, try to clean it up
    var oldSid = plasmoidRef ? plasmoidRef.configuration.sessionSid : ""
    var oldCsrf = plasmoidRef ? plasmoidRef.configuration.sessionCsrf : ""

    if (!oldSid || !oldCsrf) {
        console.log("[SessionManager] No previous session to clean up")
        callback()
        return
    }

    console.log("[SessionManager] Cleaning up previous session:", oldSid)
    Api.PiHoleClient.deleteSession(apiUrl, oldSid, oldCsrf, ok => {
        if (ok)
            console.log("[SessionManager] Previous session cleaned up")
        else
            console.log("[SessionManager] Previous session cleanup failed (may have expired)")

        callback()
    })
}

//
// --- Login Attempt ---
//
function doLogin(isRetry) {
    const now = Date.now() / 1000
    lastLoginAttempt = now
    loginInProgress = true

    console.log("[SessionManager] doLogin()")

    Api.PiHoleClient.login(apiUrl, password, res => {
        loginInProgress = false

        //
        // --- Network error ---
        //
        if (!res || res.status === 0 || res.error === "network_error") {
            console.log("[SessionManager] Network error")
            setError("error", "network_error")
            invalidateSession()
            return
        }

        //
        // --- 429: Seats exceeded ---
        //
        if (res.status === 429 || res?.json?.error?.key === "api_seats_exceeded") {
            console.log("[SessionManager] API seats exceeded")
            setError("error", "seats_exceeded")
            sessionValid = false

            if (!loginRetryActive) {
                console.log("[SessionManager] Starting login retry due to seats exceeded")
                loginRetryActive = true
                loginRetryCount = 0
                loginRetrySecondsRemaining = 60

                if (loginRetryTimer) loginRetryTimer.start()
                if (retryCountdownTimer) retryCountdownTimer.start()
            }
            return
        }

        //
        // --- 401: Invalid credentials ---
        //
        if (res.status === 401 ||
            res?.json?.error?.key === "unauthorized") {

            console.log("[SessionManager] Invalid credentials")
            setError("error", "invalid_credentials")
            sessionValid = false

            loginRetryActive = false
            if (loginRetryTimer) loginRetryTimer.stop()
            if (retryCountdownTimer) retryCountdownTimer.stop()

            if (onLoginFailure)
                onLoginFailure("invalid_credentials")

            return
        }

        //
        // --- 400: Bad request ---
        //
        if (res.status === 400) {
            console.log("[SessionManager] Bad request")
            setError("error", "bad_request")
            sessionValid = false

            if (!loginRetryActive) {
                console.log("[SessionManager] Starting login retry due to bad request")
                loginRetryActive = true
                loginRetryCount = 0
                loginRetrySecondsRemaining = 60

                if (loginRetryTimer) loginRetryTimer.start()
                if (retryCountdownTimer) retryCountdownTimer.start()
            }
            return
        }

        //
        // --- Success (200) ---
        //
        console.log("[SessionManager] Login success")

        sessionValid = true
        sid = res.sid
        csrf = res.csrf
        setError("", "")

        if(plasmoidRef) {
            plasmoidRef.configuration.sessionSid = sid
            plasmoidRef.configuration.sessionCsrf = csrf
            plasmoidRef.configuration.sessionCreated = now
        }

        loginRetryActive = false
        loginRetryCount = 0
        if (loginRetryTimer) loginRetryTimer.stop()
        if (retryCountdownTimer) retryCountdownTimer.stop()

        if (onLoginSuccess)
            onLoginSuccess(sid, csrf)
    })
}

//
// --- Login Orchestration ---
//
function performLogin(isRetry) {
    const now = Date.now() / 1000

    if (sessionValid && sid && csrf)
        return

    if (loginInProgress)
        return

    if (!isRetry && now - lastLoginAttempt < loginCooldownSeconds)
        return

    if (!isValidUrl(apiUrl)) {
        setError("error", "invalid_url")
        if (onLoginFailure)
            onLoginFailure("invalid_url")
        return
    }

    console.log("[SessionManager] performLogin()")

    loginInProgress = true

    cleanupSessions(() => {
        loginInProgress = false
        doLogin(isRetry)
    })
}

//
// --- Retry Timers ---
//
function setupRetryTimers() {
    const root = plasmoidRef
    if (!root) {
        console.log("[SessionManager] ERROR: No plasmoidRef set for retry timers")
        return
    }

    retryTimersInitialized = true


    loginRetryTimer = Qt.createQmlObject(
        'import QtQuick 2.0; Timer { interval: 60000; repeat: true }',
        root
    )

    loginRetryTimer.triggered.connect(() => {
        loginRetryCount++
        if (loginRetryCount >= MAX_RETRIES) {
            loginRetryActive = false
            if (loginRetryTimer) loginRetryTimer.stop()
            if (retryCountdownTimer) retryCountdownTimer.stop()
            if (onLoginFailure)
                onLoginFailure("retry_exhausted")
            return
        }
        performLogin(true)
    })

    retryCountdownTimer = Qt.createQmlObject(
        'import QtQuick 2.0; Timer { interval: 1000; repeat: true }',
        root
    )
    retryCountdownTimer.triggered.connect(() => {
        loginRetrySecondsRemaining--
        if (loginRetrySecondsRemaining <= 0)
            loginRetrySecondsRemaining = 60
    })
}