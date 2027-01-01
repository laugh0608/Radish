package com.radish.client

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class RadishNativeIntentPayloadsTest {
    @Test
    fun forumHandoffPayloadKeepsLargeIdsAsStrings() {
        val payload = RadishNativeIntentPayloads.forumHandoffPayload(
            postId = " 2042219067430928384 ",
            commentId = " 2042219067430928999 ",
            initialTitle = " Native discover wiring plan ",
            source = " notification ",
        )

        assertEquals(
            "{\"postId\":\"2042219067430928384\",\"source\":\"notification\",\"initialTitle\":\"Native discover wiring plan\",\"commentId\":\"2042219067430928999\"}",
            payload,
        )
    }

    @Test
    fun forumHandoffPayloadDefaultsToNotificationSource() {
        val payload = RadishNativeIntentPayloads.forumHandoffPayload(
            postId = "post-42",
            commentId = null,
            initialTitle = null,
            source = " ",
        )

        assertEquals(
            "{\"postId\":\"post-42\",\"source\":\"notification\"}",
            payload,
        )
    }

    @Test
    fun forumHandoffPayloadIgnoresBlankPostId() {
        val payload = RadishNativeIntentPayloads.forumHandoffPayload(
            postId = " ",
            commentId = "comment-1",
            initialTitle = "Ignored",
            source = "notification",
        )

        assertNull(payload)
    }

    private val callback = "radish://oidc/callback"
    private val logout = "radish://oidc/logout-complete"
    private val issuer = "iss=https%3A%2F%2Fsite.example%3A8443%2F"
    private val login = "$callback?code=abc%2B123&state=one&$issuer"

    @Test
    fun loginPreservesExactIssuerAndDecodedCode() {
        assertEquals(
            """{"type":"login","state":"one","iss":"https://site.example:8443/","code":"abc+123"}""",
            RadishNativeIntentPayloads.authCallbackPayload(login),
        )
    }

    @Test
    fun cancellationAlsoRequiresTheIssuer() {
        val error = "$callback?error=access_denied&error_description=User+canceled&state=two"
        assertNull(RadishNativeIntentPayloads.authCallbackPayload(error))
        assertEquals(
            """{"type":"login","state":"two","iss":"https://site.example:8443/","error":"access_denied","errorDescription":"User canceled"}""",
            RadishNativeIntentPayloads.authCallbackPayload("$error&$issuer"),
        )
    }

    @Test
    fun logoutPassesStateAndRejectsLoginFields() {
        assertEquals(
            """{"type":"logout","state":"bye"}""",
            RadishNativeIntentPayloads.authCallbackPayload("$logout?state=bye"),
        )
        for (suffix in listOf("", "?state=", "?state=bye&code=1", "?state=x&error=", "?state=x&state=x")) {
            assertNull(RadishNativeIntentPayloads.authCallbackPayload(logout + suffix))
        }
    }

    @Test
    fun rejectsMalformedUrisAndAmbiguousCallbackOrigins() {
        assertNull(RadishNativeIntentPayloads.authCallbackPayload(null))
        for (base in listOf(
            "https://oidc/callback", "radish://other/callback", "radish://oidc/unknown",
            "radish://user@oidc/callback", "radish://oidc:443/callback", "radish://oidc:/callback",
            "radish://oidc/%63allback", "radish://oidc/callback/", " radish://oidc/callback",
        )) {
            assertNull(RadishNativeIntentPayloads.authCallbackPayload(login.replace(callback, base)), base)
        }
        for (suffix in listOf("#", "#info", "%", "%xx", "%c3", " ")) {
            assertNull(RadishNativeIntentPayloads.authCallbackPayload(login + suffix), suffix)
        }
    }

    @Test
    fun rejectsMissingDuplicateOrInexactFields() {
        for (query in listOf(
            "code=abc&state=x", "code=abc&$issuer", "state=x&$issuer", "state=x&iss=&code=abc",
            "state=x&$issuer&code=abc&error=", "state=x&$issuer&code=abc&error=denied",
            "state=+x&$issuer&code=abc", "state=x&$issuer&code=abc%20", "state=x&$issuer%20&code=abc",
            "state=x&$issuer&code=a%00b", "state=x&$issuer&error=",
        )) {
            assertNull(RadishNativeIntentPayloads.authCallbackPayload("$callback?$query"), query)
        }
        for (extra in listOf("state=two", "%73tate=one", "%69ss=other", "code=2", "x=x&x=y")) {
            assertNull(RadishNativeIntentPayloads.authCallbackPayload("$login&$extra"), extra)
        }
    }

    @Test
    fun coldAndForegroundCallbacksSurviveUnrelatedIntentsAndDrainOnce() {
        val callbacks = PendingAuthCallbacks()
        assertTrue(callbacks.receive(login))
        assertFalse(callbacks.receive(null))
        assertFalse(callbacks.receive("radish://oidc/callback?state=other"))
        assertFalse(callbacks.receive(login))
        assertTrue(callbacks.receive("$logout?state=bye"))
        assertEquals(RadishNativeIntentPayloads.authCallbackPayload(login), callbacks.take())
        assertTrue(callbacks.hasPending)
        assertEquals("""{"type":"logout","state":"bye"}""", callbacks.take())
        assertFalse(callbacks.hasPending)
        assertNull(callbacks.take())
    }

    @Test
    fun pendingCallbacksAreBoundedAndKeepTheLatestReturn() {
        val callbacks = PendingAuthCallbacks()
        for (i in 1..6) {
            assertTrue(callbacks.receive("$logout?state=$i"))
        }
        for (i in 3..6) {
            assertEquals("""{"type":"logout","state":"$i"}""", callbacks.take())
        }
        assertNull(callbacks.take())
    }
}
