package com.example.momease

import android.content.Intent
import android.content.ClipboardManager
import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.samsung.android.sdk.health.data.HealthDataService
import com.samsung.android.sdk.health.data.permission.AccessType
import com.samsung.android.sdk.health.data.permission.Permission
import com.samsung.android.sdk.health.data.request.DataType
import com.samsung.android.sdk.health.data.request.DataTypes
import com.samsung.android.sdk.health.data.request.LocalTimeFilter
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDateTime
import java.time.LocalDate
import java.util.concurrent.atomic.AtomicBoolean

/** MomEase: retains existing lifecycle/deep-link behavior. */
class MainActivity : FlutterFragmentActivity() {
    private val tag = "MomEaseActivity"
    private val samsungChannel = "com.example.momease/samsung_health"
    private val clipboardChannel = "com.example.momease/clipboard_links"
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.d(tag, "onCreate instance=${System.identityHashCode(this)}")
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Read only a snapshot when Flutter is in the foreground. Never log copied content.
        // Matches the clipboard channel used by the Learn-link handling in main.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, clipboardChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getClipboardSnapshot" -> {
                        try {
                            val manager = getSystemService(Context.CLIPBOARD_SERVICE)
                                as ClipboardManager
                            val clip = manager.primaryClip
                            if (clip == null || clip.itemCount == 0) {
                                result.success(null)
                            } else {
                                val copiedText = clip.getItemAt(0)
                                    .coerceToText(this)?.toString().orEmpty()
                                val copiedAt = if (android.os.Build.VERSION.SDK_INT >= 26) {
                                    manager.primaryClipDescription?.timestamp ?: 0L
                                } else {
                                    0L
                                }
                                result.success(mapOf(
                                    "text" to copiedText,
                                    "timestamp" to copiedAt
                                ))
                            }
                        } catch (error: Exception) {
                            Log.w(tag, "Clipboard snapshot unavailable: ${error.javaClass.simpleName}")
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, samsungChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLatestHeartRate" -> readLatestSamsungHeartRate(result)
                    "getTodaySteps" -> readTodaySamsungSteps(result)
                    "getYesterdaySteps" -> readTodaySamsungSteps(result, yesterday = true)
                    "getLatestSleep" -> readLatestSamsungSleep(result)
                    "getHealthHistory" -> readSamsungHealthHistory(result, (call.argument<Int>("days") ?: 7).coerceIn(1, 30))
                    else -> result.notImplemented()
                }
            }
    }

    private fun readLatestSamsungHeartRate(result: MethodChannel.Result) {
        // A single Flutter result must be returned, even if the SDK reports multiple errors.
        val completed = AtomicBoolean(false)
        fun success(value: Any?) {
            if (completed.compareAndSet(false, true)) mainHandler.post { result.success(value) }
        }
        fun failure(code: String, error: Throwable) {
            Log.e(tag, "Samsung Health: $code", error)
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.error(code, error.message ?: code, null) }
            }
        }

        try {
            val store = HealthDataService.getStore(this)
            val required = setOf(Permission.of(DataTypes.HEART_RATE, AccessType.READ))

            fun fetchHeartRate() {
                try {
                    val now = LocalDateTime.now()
                    val request = DataTypes.HEART_RATE.readDataRequestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(now.minusDays(7), now))
                        .build()
                    store.readDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            // A record can contain either a single value or a time series.
                            val samples = mutableListOf<Pair<Long, Double>>()
                            response.dataList.forEach { point ->
                                point.getValue(DataType.HeartRateType.HEART_RATE)?.let { value ->
                                    point.endTime?.toEpochMilli()?.let { timestamp ->
                                        samples.add(timestamp to value.toDouble())
                                    }
                                }
                                point.getValue(DataType.HeartRateType.SERIES_DATA)?.forEach { entry ->
                                    samples.add(entry.endTime.toEpochMilli() to entry.heartRate.toDouble())
                                }
                            }
                            val latest = samples.maxByOrNull { it.first }
                            if (latest == null) {
                                success(null) // No records in the last 7 days; never fabricate BPM.
                            } else {
                                success(mapOf("bpm" to latest.second, "timestamp" to latest.first))
                            }
                        },
                        { error -> failure("SAMSUNG_READ_FAILED", error) }
                    )
                } catch (error: Exception) {
                    failure("SAMSUNG_READ_FAILED", error)
                }
            }

            store.getGrantedPermissionsAsync(required).setCallback(
                Looper.getMainLooper(),
                { granted ->
                    if (granted.containsAll(required)) {
                        fetchHeartRate()
                    } else {
                        store.requestPermissionsAsync(required, this).setCallback(
                            Looper.getMainLooper(),
                            { newlyGranted ->
                                if (newlyGranted.containsAll(required)) fetchHeartRate()
                                else failure("SAMSUNG_PERMISSION_DENIED", SecurityException("Heart rate read permission was not granted"))
                            },
                            { error -> failure("SAMSUNG_PERMISSION_FAILED", error) }
                        )
                    }
                },
                { error -> failure("SAMSUNG_PERMISSION_CHECK_FAILED", error) }
            )
        } catch (error: Exception) {
            failure("SAMSUNG_INIT_FAILED", error)
        }
    }

    // Samsung Health StepsType.TOTAL is an aggregate, not a raw step record.
    // It avoids summing overlapping samples from different devices.
    private fun readTodaySamsungSteps(result: MethodChannel.Result, yesterday: Boolean = false) {
        val completed = AtomicBoolean(false)
        fun success(value: Any?) {
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.success(value) }
            }
        }
        fun failure(code: String, error: Throwable) {
            Log.e(tag, "Samsung Health steps: $code", error)
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.error(code, error.message ?: code, null) }
            }
        }

        try {
            val store = HealthDataService.getStore(this)
            val required = setOf(Permission.of(DataTypes.STEPS, AccessType.READ))

            fun fetchSteps() {
                try {
                    val now = LocalDateTime.now()
                    val day = if (yesterday) now.toLocalDate().minusDays(1) else now.toLocalDate()
                    val end = if (yesterday) day.plusDays(1).atStartOfDay() else now
                    val request = DataType.StepsType.TOTAL.requestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(day.atStartOfDay(), end))
                        .build()
                    store.aggregateDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            // Empty response means no recorded data; do not invent zero steps.
                            val values = response.dataList.mapNotNull { it.value }
                            if (values.isEmpty() || values.any { it < 0L }) {
                                success(null)
                            } else if (yesterday) {
                                // complete means the query covers a closed calendar day,
                                // not that the wearable was worn for the entire day.
                                if (LocalDate.now().minusDays(1) != day) {
                                    success(null)
                                } else {
                                    success(mapOf(
                                        "steps" to values.sum(),
                                        "date" to day.toString(),
                                        "complete" to true
                                    ))
                                }
                            } else {
                                success(values.sum())
                            }
                        },
                        { error -> failure("SAMSUNG_STEPS_READ_FAILED", error) }
                    )
                } catch (error: Exception) {
                    failure("SAMSUNG_STEPS_READ_FAILED", error)
                }
            }

            store.getGrantedPermissionsAsync(required).setCallback(
                Looper.getMainLooper(),
                { granted ->
                    if (granted.containsAll(required)) {
                        fetchSteps()
                    } else {
                        store.requestPermissionsAsync(required, this).setCallback(
                            Looper.getMainLooper(),
                            { newlyGranted ->
                                if (newlyGranted.containsAll(required)) fetchSteps()
                                else failure("SAMSUNG_STEPS_PERMISSION_DENIED", SecurityException("Steps permission not granted"))
                            },
                            { error -> failure("SAMSUNG_STEPS_PERMISSION_FAILED", error) }
                        )
                    }
                },
                { error -> failure("SAMSUNG_STEPS_PERMISSION_CHECK_FAILED", error) }
            )
        } catch (error: Exception) {
            failure("SAMSUNG_STEPS_INIT_FAILED", error)
        }
    }

    // Latest real Samsung Health sleep record from the past 7 days.
    // Sleep score and stages are optional; absent values remain null.
    private fun readLatestSamsungSleep(result: MethodChannel.Result) {
        val completed = AtomicBoolean(false)
        fun success(value: Any?) {
            if (completed.compareAndSet(false, true)) mainHandler.post { result.success(value) }
        }
        fun failure(code: String, error: Throwable) {
            Log.e(tag, "Samsung Health sleep: $code", error)
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.error(code, error.message ?: code, null) }
            }
        }

        try {
            val store = HealthDataService.getStore(this)
            val required = setOf(Permission.of(DataTypes.SLEEP, AccessType.READ))

            fun fetchSleep() {
                try {
                    val now = LocalDateTime.now()
                    val request = DataTypes.SLEEP.readDataRequestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(now.minusDays(7), now))
                        .build()
                    store.readDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            try {
                                val latest = response.dataList.maxByOrNull { it.endTime?.toEpochMilli() ?: Long.MIN_VALUE }
                                if (latest == null) {
                                    success(null)
                                } else {
                                    val duration = latest.getValue(DataType.SleepType.DURATION)
                                    val sessions = latest.getValue(DataType.SleepType.SESSIONS)
                                    val score = latest.getValue(DataType.SleepType.SLEEP_SCORE)
                                    val stageMinutes = mutableMapOf(
                                        "deep" to 0L, "light" to 0L,
                                        "rem" to 0L, "awake" to 0L
                                    )
                                    var hasStages = false
                                    sessions?.forEach { session ->
                                        session.stages?.forEach { stage ->
                                            val key = when (stage.stage) {
                                                DataType.SleepType.StageType.DEEP -> "deep"
                                                DataType.SleepType.StageType.LIGHT -> "light"
                                                DataType.SleepType.StageType.REM -> "rem"
                                                DataType.SleepType.StageType.AWAKE -> "awake"
                                                else -> null
                                            }
                                            if (key != null) {
                                                hasStages = true
                                                val minutes = java.time.Duration.between(
                                                    stage.startTime, stage.endTime
                                                ).toMinutes().coerceAtLeast(0L)
                                                stageMinutes[key] = (stageMinutes[key] ?: 0L) + minutes
                                            }
                                        }
                                    }
                                    success(mapOf(
                                        "startTime" to latest.startTime?.toEpochMilli(),
                                        "endTime" to latest.endTime?.toEpochMilli(),
                                        "durationMinutes" to duration?.toMinutes(),
                                        "sleepScore" to score,
                                        "stageMinutes" to (if (hasStages) stageMinutes else null)
                                    ))
                                }
                            } catch (error: Exception) {
                                failure("SAMSUNG_SLEEP_PARSE_FAILED", error)
                            }
                        },
                        { error -> failure("SAMSUNG_SLEEP_READ_FAILED", error) }
                    )
                } catch (error: Exception) {
                    failure("SAMSUNG_SLEEP_READ_FAILED", error)
                }
            }

            store.getGrantedPermissionsAsync(required).setCallback(
                Looper.getMainLooper(),
                { granted ->
                    if (granted.containsAll(required)) {
                        fetchSleep()
                    } else {
                        store.requestPermissionsAsync(required, this).setCallback(
                            Looper.getMainLooper(),
                            { newlyGranted ->
                                if (newlyGranted.containsAll(required)) fetchSleep()
                                else failure("SAMSUNG_SLEEP_PERMISSION_DENIED", SecurityException("Sleep read permission not granted"))
                            },
                            { error -> failure("SAMSUNG_SLEEP_PERMISSION_FAILED", error) }
                        )
                    }
                },
                { error -> failure("SAMSUNG_SLEEP_PERMISSION_CHECK_FAILED", error) }
            )
        } catch (error: Exception) {
            failure("SAMSUNG_SLEEP_INIT_FAILED", error)
        }
    }


    /**
     * Read previously stored Samsung Health measurements (no generated values).
     * Does not change the existing three dashboard methods.
     * Heart = actual sample timestamps; sleep = full record end time;
     * steps = one Samsung aggregate per local calendar day.
     */
    private fun readSamsungHealthHistory(result: MethodChannel.Result, days: Int) {
        val completed = AtomicBoolean(false)
        fun success(items: List<Map<String, Any>>) {
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.success(items) }
            }
        }
        fun failure(code: String, error: Throwable) {
            Log.e(tag, "Samsung history: $code (${error.javaClass.simpleName})")
            if (completed.compareAndSet(false, true)) {
                mainHandler.post { result.error(code, "Samsung Health history read failed", null) }
            }
        }

        try {
            val store = HealthDataService.getStore(this)
            val required = setOf(
                Permission.of(DataTypes.HEART_RATE, AccessType.READ),
                Permission.of(DataTypes.STEPS, AccessType.READ),
                Permission.of(DataTypes.SLEEP, AccessType.READ)
            )
            val entries = mutableListOf<Map<String, Any>>()
            val today = LocalDate.now()
            val fromDay = today.minusDays(days.toLong() - 1)
            val now = LocalDateTime.now()

            fun readSteps(dayOffset: Int) {
                if (dayOffset >= days) {
                    success(entries)
                    return
                }
                try {
                    val day = fromDay.plusDays(dayOffset.toLong())
                    val end = if (day == today) now else day.plusDays(1).atStartOfDay()
                    val request = DataType.StepsType.TOTAL.requestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(day.atStartOfDay(), end))
                        .build()
                    store.aggregateDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            val present = response.dataList.mapNotNull { it.value }
                            if (present.isNotEmpty()) {
                                entries.add(mapOf(
                                    "type" to "steps",
                                    "value" to present.sum().toDouble(),
                                    "timestamp" to day.atStartOfDay()
                                        .atZone(java.time.ZoneId.systemDefault())
                                        .toInstant().toEpochMilli()
                                ))
                            }
                            readSteps(dayOffset + 1)
                        },
                        { error -> failure("HISTORY_STEPS_FAILED", error) }
                    )
                } catch (error: Exception) { failure("HISTORY_STEPS_FAILED", error) }
            }

            fun readSleep() {
                try {
                    val request = DataTypes.SLEEP.readDataRequestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(fromDay.minusDays(1).atStartOfDay(), now))
                        .build()
                    store.readDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            try {
                                response.dataList.forEach { point ->
                                    val end = point.endTime ?: return@forEach
                                    val duration = point.getValue(DataType.SleepType.DURATION)
                                    if (duration != null && duration.toMinutes() >= 0L) {
                                        val timestamp = end.toEpochMilli()
                                        // Save only records whose end date is in the requested window.
                                        val endDay = java.time.Instant.ofEpochMilli(timestamp)
                                            .atZone(java.time.ZoneId.systemDefault()).toLocalDate()
                                        if (!endDay.isBefore(fromDay) && !endDay.isAfter(today)) {
                                            entries.add(mapOf(
                                                "type" to "sleep",
                                                "value" to duration.toMinutes().toDouble(),
                                                "timestamp" to timestamp
                                            ))
                                        }
                                    }
                                }
                                readSteps(0)
                            } catch (error: Exception) { failure("HISTORY_SLEEP_PARSE_FAILED", error) }
                        },
                        { error -> failure("HISTORY_SLEEP_FAILED", error) }
                    )
                } catch (error: Exception) { failure("HISTORY_SLEEP_FAILED", error) }
            }

            fun readHeart() {
                try {
                    val request = DataTypes.HEART_RATE.readDataRequestBuilder
                        .setLocalTimeFilter(LocalTimeFilter.of(fromDay.atStartOfDay(), now))
                        .build()
                    store.readDataAsync(request).setCallback(
                        Looper.getMainLooper(),
                        { response ->
                            try {
                                val unique = mutableMapOf<Long, Double>()
                                response.dataList.forEach { point ->
                                    point.getValue(DataType.HeartRateType.HEART_RATE)?.let { value ->
                                        point.endTime?.toEpochMilli()?.let { time ->
                                            if (value.toDouble() > 0) unique[time] = value.toDouble()
                                        }
                                    }
                                    point.getValue(DataType.HeartRateType.SERIES_DATA)?.forEach { sample ->
                                        val bpm = sample.heartRate.toDouble()
                                        if (bpm > 0) unique[sample.endTime.toEpochMilli()] = bpm
                                    }
                                }
                                unique.forEach { (timestamp, bpm) ->
                                    entries.add(mapOf(
                                        "type" to "heart_rate",
                                        "value" to bpm,
                                        "timestamp" to timestamp
                                    ))
                                }
                                readSleep()
                            } catch (error: Exception) { failure("HISTORY_HEART_PARSE_FAILED", error) }
                        },
                        { error -> failure("HISTORY_HEART_FAILED", error) }
                    )
                } catch (error: Exception) { failure("HISTORY_HEART_FAILED", error) }
            }

            store.getGrantedPermissionsAsync(required).setCallback(
                Looper.getMainLooper(),
                { granted ->
                    if (granted.containsAll(required)) readHeart()
                    else store.requestPermissionsAsync(required, this).setCallback(
                        Looper.getMainLooper(),
                        { newPermissions ->
                            if (newPermissions.containsAll(required)) readHeart()
                            else failure("HISTORY_PERMISSION_DENIED", SecurityException("History permissions denied"))
                        },
                        { error -> failure("HISTORY_PERMISSION_FAILED", error) }
                    )
                },
                { error -> failure("HISTORY_PERMISSION_CHECK_FAILED", error) }
            )
        } catch (error: Exception) { failure("HISTORY_INIT_FAILED", error) }
    }

    override fun onNewIntent(intent: Intent) {
        Log.d(tag, "onNewIntent instance=${System.identityHashCode(this)} hasData=${intent.data != null}")
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        Log.d(tag, "onResume instance=${System.identityHashCode(this)}")
    }

    override fun onPause() {
        Log.d(tag, "onPause instance=${System.identityHashCode(this)}")
        super.onPause()
    }
}
