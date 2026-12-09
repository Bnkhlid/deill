package com.dill.app.dill_app

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.dill.app/launcher")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (!url.isNullOrBlank()) {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text")
                        if (!text.isNullOrBlank()) {
                            try {
                                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = "text/plain"
                                    putExtra(Intent.EXTRA_TEXT, text)
                                }
                                val chooser = Intent.createChooser(sendIntent, null)
                                chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(chooser)
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.dill.app/compass")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var sensorManager: SensorManager? = null
                private var listener: SensorEventListener? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    sensorManager = sm
                    val rotSensor = sm?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                    val accelSensor = sm?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    val magSensor = sm?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
                    if (sm == null || (rotSensor == null && (accelSensor == null || magSensor == null))) {
                        events?.success(null)
                        return
                    }

                    val gravity = FloatArray(3)
                    val geomagnetic = FloatArray(3)
                    var hasGravity = false
                    var hasMag = false
                    val rotMatrix = FloatArray(9)
                    val orientation = FloatArray(3)

                    val sensorListener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            var deg: Double? = null
                            if (event.sensor.type == Sensor.TYPE_ROTATION_VECTOR) {
                                SensorManager.getRotationMatrixFromVector(rotMatrix, event.values)
                                SensorManager.getOrientation(rotMatrix, orientation)
                                val rad = orientation[0].toDouble()
                                deg = (Math.toDegrees(rad) + 360.0) % 360.0
                            } else if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
                                System.arraycopy(event.values, 0, gravity, 0, 3)
                                hasGravity = true
                            } else if (event.sensor.type == Sensor.TYPE_MAGNETIC_FIELD) {
                                System.arraycopy(event.values, 0, geomagnetic, 0, 3)
                                hasMag = true
                            }
                            if (deg == null && hasGravity && hasMag) {
                                if (SensorManager.getRotationMatrix(rotMatrix, null, gravity, geomagnetic)) {
                                    SensorManager.getOrientation(rotMatrix, orientation)
                                    val rad = orientation[0].toDouble()
                                    deg = (Math.toDegrees(rad) + 360.0) % 360.0
                                }
                            }
                            if (deg != null) {
                                events?.success(deg)
                            }
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    listener = sensorListener
                    if (rotSensor != null) {
                        sm.registerListener(sensorListener, rotSensor, SensorManager.SENSOR_DELAY_UI)
                    } else {
                        sm.registerListener(sensorListener, accelSensor, SensorManager.SENSOR_DELAY_UI)
                        sm.registerListener(sensorListener, magSensor, SensorManager.SENSOR_DELAY_UI)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { sensorManager?.unregisterListener(it) }
                    listener = null
                }
            })
    }
}
