package com.radish.client

import java.net.URI
import java.net.URISyntaxException
import java.net.URLDecoder

internal object RadishNativeIntentPayloads {
    fun forumHandoffPayload(
        postId: String?,
        commentId: String?,
        initialTitle: String?,
        source: String?,
    ): String? {
        val normalizedPostId = postId.normalizedOrNull() ?: return null

        return jsonObject(
            "postId" to normalizedPostId,
            "source" to (source.normalizedOrNull() ?: "notification"),
            "initialTitle" to initialTitle.normalizedOrNull(),
            "commentId" to commentId.normalizedOrNull(),
        )
    }

    fun authCallbackPayload(rawUri: String?): String? {
        if (rawUri == null) return null
        val uri = try {
            URI(rawUri)
        } catch (_: URISyntaxException) {
            return null
        }
        // 使用原始 authority 和 path，拒绝用户信息、端口和编码后的路径别名。
        if (uri.scheme != "radish" || uri.rawAuthority != "oidc" || uri.rawFragment != null) {
            return null
        }

        val query = parseQuery(uri.rawQuery ?: return null) ?: return null
        val state = query["state"]?.takeIf(::isExactValue) ?: return null
        val code = query["code"]
        val error = query["error"]
        return when (uri.rawPath) {
            "/callback" -> {
                val issuer = query["iss"]?.takeIf(::isExactValue) ?: return null
                val outcome = code ?: error ?: return null
                if (code != null && error != null || !isExactValue(outcome)) return null
                jsonObject(
                    "type" to "login",
                    "state" to state,
                    "iss" to issuer,
                    "code" to code,
                    "error" to error,
                    "errorDescription" to query["error_description"]?.takeIf { error != null },
                )
            }
            "/logout-complete" -> {
                if (code != null || error != null) return null
                jsonObject("type" to "logout", "state" to state)
            }
            else -> null
        }
    }

    private fun isExactValue(value: String): Boolean =
        value.isNotEmpty() && value == value.trim() && value.none { it.isISOControl() }

    private fun parseQuery(rawQuery: String): Map<String, String>? {
        val fields = mutableMapOf<String, String>()
        for (pair in rawQuery.split('&')) {
            val key = URLDecoder.decode(pair.substringBefore('='), Charsets.UTF_8.name())
            // 解码后再比对，state 与 %73tate 等价，不能以末值覆盖。
            if (!isExactValue(key) || key in fields) return null
            val value = URLDecoder.decode(pair.substringAfter('=', ""), Charsets.UTF_8.name())
            if ('\uFFFD' in key || '\uFFFD' in value) return null
            fields[key] = value
        }
        return fields
    }

    private fun jsonObject(vararg fields: Pair<String, String?>): String {
        return fields
            .mapNotNull { (key, value) ->
                value?.let { "\"${escapeJson(key)}\":\"${escapeJson(it)}\"" }
            }
            .joinToString(prefix = "{", postfix = "}", separator = ",")
    }

    private fun escapeJson(value: String): String {
        return buildString {
            for (char in value) {
                when (char) {
                    '\\' -> append("\\\\")
                    '"' -> append("\\\"")
                    '\b' -> append("\\b")
                    '\u000C' -> append("\\f")
                    '\n' -> append("\\n")
                    '\r' -> append("\\r")
                    '\t' -> append("\\t")
                    else -> {
                        if (char.code < 0x20) {
                            append("\\u")
                            append(char.code.toString(16).padStart(4, '0'))
                        } else {
                            append(char)
                        }
                    }
                }
            }
        }
    }

    private fun String?.normalizedOrNull(): String? {
        val normalized = this?.trim()
        return if (normalized.isNullOrEmpty()) null else normalized
    }
}

// 冷启动与 onNewIntent 共用一个有界内存队列，非认证 Intent 不得清空待取回调。
internal class PendingAuthCallbacks {
    private val pending = ArrayDeque<String>()

    val hasPending: Boolean get() = pending.isNotEmpty()

    fun receive(rawUri: String?): Boolean {
        val payload = RadishNativeIntentPayloads.authCallbackPayload(rawUri) ?: return false
        if (payload in pending) return false
        if (pending.size >= 4) pending.removeFirst()
        pending.addLast(payload)
        return true
    }

    fun take(): String? = pending.removeFirstOrNull()
}
