package com.example.lutoreco_system

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL =
            "lutoreco/native_yolo"
    }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        val messenger =
            flutterEngine.dartExecutor.binaryMessenger

        val taskQueue =
            messenger.makeBackgroundTaskQueue()

        val engine =
            NativeYoloEngine(applicationContext)

        MethodChannel(
            messenger,
            CHANNEL,
            StandardMethodCodec.INSTANCE,
            taskQueue
        ).setMethodCallHandler { call, result ->

            try {
                when (call.method) {

                    "selfTest" -> {
                        result.success(
                            engine.selfTest()
                        )
                    }

                    "detectImage" -> {

                        val bytes =
                            call.argument<ByteArray>(
                                "imageBytes"
                            )

                        if (bytes == null || bytes.isEmpty()) {

                            result.error(
                                "INVALID_IMAGE",
                                "No image was provided",
                                null
                            )

                        } else {

                            result.success(
                                engine.detectImage(bytes)
                            )
                        }
                    }

                    else -> result.notImplemented()
                }

            } catch (error: Exception) {

                result.error(
                    "YOLO_ERROR",
                    error.message
                        ?: "Native inference failed",
                    null
                )

            } catch (error: LinkageError) {

                result.error(
                    "LITERT_RUNTIME_ERROR",
                    error.message
                        ?: "LiteRT could not load",
                    null
                )
            }
        }
    }
}