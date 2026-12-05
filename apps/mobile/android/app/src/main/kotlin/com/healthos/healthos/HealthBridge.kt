package com.healthos.healthos

import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.lifecycleScope
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.LocalDateTime
import java.time.Period
import java.time.ZoneId
import kotlin.reflect.KClass
import kotlinx.coroutines.launch

private typealias Sample = Map<String, Any>

class HealthBridge(private val activity: MainActivity, channel: MethodChannel) {
    private val types =
        mapOf(
            "steps" to StepsRecord::class,
            "distance" to DistanceRecord::class,
            "activeEnergy" to ActiveCaloriesBurnedRecord::class,
            "workouts" to ExerciseSessionRecord::class,
            "weight" to WeightRecord::class,
            "bodyFat" to BodyFatRecord::class,
            "sleep" to SleepSessionRecord::class,
            "restingHeartRate" to RestingHeartRateRecord::class,
            "heartRate" to HeartRateRecord::class,
        )
    private val client by lazy { HealthConnectClient.getOrCreate(activity) }
    private var pending: MethodChannel.Result? = null
    private val ask =
        activity.registerForActivityResult(
            PermissionController.createRequestPermissionResultContract()
        ) { grants ->
            pending?.success(
                types
                    .filterValues { HealthPermission.getReadPermission(it) in grants }
                    .keys
                    .toList()
            )
            pending = null
        }

    init {
        channel.setMethodCallHandler { call, result ->
            activity.lifecycleScope.launch {
                try {
                    val status = HealthConnectClient.getSdkStatus(activity)
                    when (call.method) {
                        "status" ->
                            result.success(
                                when (status) {
                                    HealthConnectClient.SDK_AVAILABLE -> "available"
                                    HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED ->
                                        "install"
                                    else -> "unavailable"
                                }
                            )
                        "settings" -> {
                            activity.startActivity(
                                if (status == HealthConnectClient.SDK_AVAILABLE)
                                    Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
                                else
                                    Intent(
                                        Intent.ACTION_VIEW,
                                        Uri.parse(
                                            "https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata"
                                        ),
                                    )
                            )
                            result.success(null)
                        }
                        "request" -> {
                            val keys = call.argument<List<String>>("categories").orEmpty()
                            val permissions =
                                keys
                                    .map { HealthPermission.getReadPermission(types.getValue(it)) }
                                    .toSet()
                            if (pending != null)
                                result.error("busy", "Permission request in progress.", null)
                            else if (permissions.isEmpty()) result.success(emptyList<String>())
                            else {
                                pending = result
                                ask.launch(permissions)
                            }
                        }
                        "granted" -> {
                            val granted = client.permissionController.getGrantedPermissions()
                            result.success(
                                types
                                    .filterValues {
                                        HealthPermission.getReadPermission(it) in granted
                                    }
                                    .keys
                                    .toList()
                            )
                        }
                        "revoke" -> {
                            client.permissionController.revokeAllPermissions()
                            result.success(null)
                        }
                        "read" -> {
                            val metric = call.argument<String>("metric")!!
                            if (
                                HealthPermission.getReadPermission(types.getValue(metric)) !in
                                    client.permissionController.getGrantedPermissions()
                            )
                                result.success(
                                    mapOf("status" to "denied", "records" to emptyList<Sample>())
                                )
                            else
                                result.success(
                                    mapOf(
                                        "status" to "ok",
                                        "records" to
                                            read(
                                                metric,
                                                Instant.ofEpochMilli(
                                                    call.argument<Number>("from")!!.toLong()
                                                ),
                                                Instant.ofEpochMilli(
                                                    call.argument<Number>("to")!!.toLong()
                                                ),
                                            ),
                                    )
                                )
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    if (pending === result) pending = null
                    result.error(
                        if (e is SecurityException) "denied" else "unavailable",
                        "Health Connect could not finish this request.",
                        null,
                    )
                }
            }
        }
    }

    private fun row(
        id: String,
        source: String,
        start: Instant,
        end: Instant,
        value: Double,
        label: String = "",
    ): Sample =
        mapOf(
            "id" to id,
            "source" to source,
            "start" to start.toEpochMilli(),
            "end" to end.toEpochMilli(),
            "value" to value,
            "label" to label,
        )

    private suspend fun <T : Record> records(
        type: KClass<T>,
        from: Instant,
        to: Instant,
        convert: (T) -> List<Sample>,
    ): List<Sample> {
        var token: String? = null
        val list = mutableListOf<Sample>()
        do {
            val page =
                client.readRecords(
                    ReadRecordsRequest(
                        type,
                        TimeRangeFilter.between(from, to),
                        pageSize = 1000,
                        pageToken = token,
                    )
                )
            for (r in page.records) list.addAll(convert(r))
            token = page.pageToken
        } while (token != null)
        return list
    }

    private suspend fun read(metric: String, from: Instant, to: Instant): List<Sample> {
        val zone = ZoneId.systemDefault()
        if (metric in setOf("steps", "distance", "activeEnergy", "heartRate", "restingHeartRate")) {
            val metrics =
                when (metric) {
                    "steps" -> setOf(StepsRecord.COUNT_TOTAL)
                    "distance" -> setOf(DistanceRecord.DISTANCE_TOTAL)
                    "heartRate" -> setOf(HeartRateRecord.BPM_AVG)
                    "restingHeartRate" -> setOf(RestingHeartRateRecord.BPM_AVG)
                    else -> setOf(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL)
                }
            val periods =
                client.aggregateGroupByPeriod(
                    AggregateGroupByPeriodRequest(
                        metrics,
                        TimeRangeFilter.between(
                            LocalDateTime.ofInstant(from, zone),
                            LocalDateTime.ofInstant(to, zone),
                        ),
                        Period.ofDays(1),
                    )
                )
            return periods.mapNotNull { p ->
                val v =
                    when (metric) {
                        "steps" -> p.result[StepsRecord.COUNT_TOTAL]?.toDouble()
                        "distance" -> p.result[DistanceRecord.DISTANCE_TOTAL]?.inMeters
                        "heartRate" -> p.result[HeartRateRecord.BPM_AVG]?.toDouble()
                        "restingHeartRate" -> p.result[RestingHeartRateRecord.BPM_AVG]?.toDouble()
                        else ->
                            p.result[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]
                                ?.inKilocalories
                    }
                val start = p.startTime.atZone(zone).toInstant()
                v?.let {
                    row(
                        "$metric/${p.startTime}",
                        p.result.dataOrigins
                            .map { it.packageName }
                            .sorted()
                            .joinToString(", ")
                            .ifEmpty { "Health Connect" },
                        start,
                        minOf(p.endTime.atZone(zone).toInstant(), to),
                        it,
                    )
                }
            }
        }
        return when (metric) {
            "weight" ->
                records(WeightRecord::class, from, to) {
                    listOf(
                        row(
                            it.metadata.id,
                            it.metadata.dataOrigin.packageName,
                            it.time,
                            it.time,
                            it.weight.inKilograms,
                        )
                    )
                }
            "bodyFat" ->
                records(BodyFatRecord::class, from, to) {
                    listOf(
                        row(
                            it.metadata.id,
                            it.metadata.dataOrigin.packageName,
                            it.time,
                            it.time,
                            it.percentage.value,
                        )
                    )
                }
            "workouts" ->
                records(ExerciseSessionRecord::class, from, to) { r ->
                    val name =
                        when (r.exerciseType) {
                            ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "Walking"
                            ExerciseSessionRecord.EXERCISE_TYPE_RUNNING -> "Running"
                            ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
                            ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING -> "Strength training"
                            ExerciseSessionRecord.EXERCISE_TYPE_BIKING -> "Cycling"
                            else -> "Exercise"
                        }
                    listOf(
                        row(
                            r.metadata.id,
                            r.metadata.dataOrigin.packageName,
                            r.startTime,
                            r.endTime,
                            0.0,
                            r.title ?: name,
                        )
                    )
                }
            "sleep" ->
                records(SleepSessionRecord::class, from, to) { r ->
                    if (r.stages.isEmpty())
                        listOf(
                            row(
                                r.metadata.id,
                                r.metadata.dataOrigin.packageName,
                                r.startTime,
                                r.endTime,
                                0.0,
                                "Sleep session",
                            )
                        )
                    else
                        r.stages.mapIndexedNotNull { i, s ->
                            if (
                                s.stage in
                                    setOf(
                                        SleepSessionRecord.STAGE_TYPE_SLEEPING,
                                        SleepSessionRecord.STAGE_TYPE_DEEP,
                                        SleepSessionRecord.STAGE_TYPE_LIGHT,
                                        SleepSessionRecord.STAGE_TYPE_REM,
                                    )
                            )
                                row(
                                    "${r.metadata.id}/$i",
                                    r.metadata.dataOrigin.packageName,
                                    s.startTime,
                                    s.endTime,
                                    0.0,
                                    "Asleep",
                                )
                            else null
                        }
                }
            else -> emptyList()
        }
    }
}
