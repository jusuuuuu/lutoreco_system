package com.example.lutoreco_system

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Build
import android.os.SystemClock

import com.google.ai.edge.litert.Accelerator
import com.google.ai.edge.litert.CompiledModel
import com.google.ai.edge.litert.TensorBuffer

import java.io.ByteArrayInputStream
import java.nio.ByteBuffer

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class NativeYoloEngine(
    private val context: Context
) {

    companion object {
        private const val MODEL_NAME =
            "lutoreco_yolo.tflite"

        private const val IMAGE_SIZE = 416
        private const val CHANNELS = 3
        private const val OUTPUT_CHANNELS = 14
        private const val PREDICTIONS = 3549

        private const val CONFIDENCE_THRESHOLD = 0.25f
        private const val IOU_THRESHOLD = 0.70f
        private const val MAX_DETECTIONS = 300

        private val LABELS = listOf(
            "chicken",
            "pork",
            "beef",
            "milkfish",
            "tilapia",
            "shrimp",
            "egg",
            "eggplant",
            "sayote",
            "mung beans"
        )
    }

    private data class Detection(
        val classId: Int,
        val confidence: Float,
        val x1: Float,
        val y1: Float,
        val x2: Float,
        val y2: Float
    )

    private data class PreparedImage(
        val input: FloatArray,
        val width: Int,
        val height: Int,
        val scaleX: Float,
        val scaleY: Float,
        val padX: Int,
        val padY: Int
    )

    private data class InferenceResult(
        val output: FloatArray,
        val inferenceMs: Long
    )

    private fun runInference(
        input: FloatArray
    ): InferenceResult {

        val model = CompiledModel.create(
            context.assets,
            MODEL_NAME,
            CompiledModel.Options(Accelerator.CPU)
        )

        var inputBuffers = emptyList<TensorBuffer>()
        var outputBuffers = emptyList<TensorBuffer>()

        try {
            inputBuffers = model.createInputBuffers()
            outputBuffers = model.createOutputBuffers()

            check(inputBuffers.size == 1)
            check(outputBuffers.size == 1)

            inputBuffers[0].writeFloat(input)

            val start = SystemClock.elapsedRealtime()

            model.run(inputBuffers, outputBuffers)

            val inferenceMs =
                SystemClock.elapsedRealtime() - start

            val output = outputBuffers[0].readFloat()

            check(
                output.size ==
                    OUTPUT_CHANNELS * PREDICTIONS
            ) {
                "Unexpected output size: ${output.size}"
            }

            check(output.all { it.isFinite() }) {
                "Invalid model output"
            }

            return InferenceResult(
                output,
                inferenceMs
            )

        } finally {
            inputBuffers.forEach { it.close() }
            outputBuffers.forEach { it.close() }
            model.close()
        }
    }

    fun selfTest(): Map<String, Any> {

        val start = SystemClock.elapsedRealtime()

        val input = FloatArray(
            CHANNELS * IMAGE_SIZE * IMAGE_SIZE
        )

        val result = runInference(input)

        return mapOf(
            "success" to true,
            "model" to MODEL_NAME,
            "runtime" to "Google LiteRT 2.3.0",
            "device" to "Android CPU",
            "inputShape" to listOf(
                1, CHANNELS, IMAGE_SIZE, IMAGE_SIZE
            ),
            "outputShape" to listOf(
                1, OUTPUT_CHANNELS, PREDICTIONS
            ),
            "outputValues" to result.output.size,
            "classCount" to LABELS.size,
            "classes" to LABELS,
            "inferenceMs" to result.inferenceMs,
            "totalMs" to (
                SystemClock.elapsedRealtime() - start
            ),
            "message" to
                "Native Android inference passed"
        )
    }

    private fun decodeImage(
        bytes: ByteArray
    ): Bitmap {

        require(bytes.isNotEmpty()) {
            "Image is empty"
        }

        require(bytes.size <= 25 * 1024 * 1024) {
            "Image exceeds the 25 MB limit"
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {

            val source = ImageDecoder.createSource(
                ByteBuffer.wrap(bytes)
            )

            return ImageDecoder.decodeBitmap(source) {
                decoder, info, _ ->

                decoder.allocator =
                    ImageDecoder.ALLOCATOR_SOFTWARE

                var sample = 1

                while (
                    max(
                        info.size.width,
                        info.size.height
                    ) / sample > 2048
                ) {
                    sample *= 2
                }

                decoder.setTargetSampleSize(sample)
            }
        }

        val bounds = BitmapFactory.Options().apply {
            inJustDecodeBounds = true
        }

        BitmapFactory.decodeByteArray(
            bytes,
            0,
            bytes.size,
            bounds
        )

        var sample = 1

        while (
            max(
                bounds.outWidth,
                bounds.outHeight
            ) / sample > 2048
        ) {
            sample *= 2
        }

        val options = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }

        val bitmap = BitmapFactory.decodeByteArray(
            bytes,
            0,
            bytes.size,
            options
        ) ?: throw IllegalArgumentException(
            "Unable to decode image"
        )

        val orientation = try {
            val exif = ExifInterface(
                ByteArrayInputStream(bytes)
            )

            exif.getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL
            )
        } catch (_: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }

        val matrix = Matrix()

        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL ->
                matrix.setScale(-1f, 1f)

            ExifInterface.ORIENTATION_ROTATE_180 ->
                matrix.setRotate(180f)

            ExifInterface.ORIENTATION_FLIP_VERTICAL ->
                matrix.setScale(1f, -1f)

            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.setRotate(90f)
                matrix.postScale(-1f, 1f)
            }

            ExifInterface.ORIENTATION_ROTATE_90 ->
                matrix.setRotate(90f)

            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.setRotate(-90f)
                matrix.postScale(-1f, 1f)
            }

            ExifInterface.ORIENTATION_ROTATE_270 ->
                matrix.setRotate(270f)
        }

        if (matrix.isIdentity) {
            return bitmap
        }

        val corrected = Bitmap.createBitmap(
            bitmap,
            0,
            0,
            bitmap.width,
            bitmap.height,
            matrix,
            true
        )

        if (corrected !== bitmap) {
            bitmap.recycle()
        }

        return corrected
    }

    private fun preprocess(
        bytes: ByteArray
    ): PreparedImage {

        val bitmap = decodeImage(bytes)

        val originalWidth = bitmap.width
        val originalHeight = bitmap.height

        val scale = min(
            IMAGE_SIZE.toFloat() / originalWidth,
            IMAGE_SIZE.toFloat() / originalHeight
        )

        val resizedWidth = max(
            1,
            (originalWidth * scale).roundToInt()
        )

        val resizedHeight = max(
            1,
            (originalHeight * scale).roundToInt()
        )

        val padX = (IMAGE_SIZE - resizedWidth) / 2
        val padY = (IMAGE_SIZE - resizedHeight) / 2

        val resized = Bitmap.createScaledBitmap(
            bitmap,
            resizedWidth,
            resizedHeight,
            true
        )

        val letterbox = Bitmap.createBitmap(
            IMAGE_SIZE,
            IMAGE_SIZE,
            Bitmap.Config.ARGB_8888
        )

        try {
            val canvas = Canvas(letterbox)

            canvas.drawColor(
                Color.rgb(114, 114, 114)
            )

            canvas.drawBitmap(
                resized,
                padX.toFloat(),
                padY.toFloat(),
                null
            )

            val pixelCount =
                IMAGE_SIZE * IMAGE_SIZE

            val pixels = IntArray(pixelCount)

            letterbox.getPixels(
                pixels,
                0,
                IMAGE_SIZE,
                0,
                0,
                IMAGE_SIZE,
                IMAGE_SIZE
            )

            // BCHW layout:
            // All red values, then green, then blue.

            val input = FloatArray(
                CHANNELS * pixelCount
            )

            for (i in pixels.indices) {

                val pixel = pixels[i]

                input[i] =
                    Color.red(pixel) / 255f

                input[pixelCount + i] =
                    Color.green(pixel) / 255f

                input[2 * pixelCount + i] =
                    Color.blue(pixel) / 255f
            }

            return PreparedImage(
                input = input,
                width = originalWidth,
                height = originalHeight,
                scaleX = resizedWidth.toFloat() /
                    originalWidth,
                scaleY = resizedHeight.toFloat() /
                    originalHeight,
                padX = padX,
                padY = padY
            )

        } finally {
            letterbox.recycle()

            if (resized !== bitmap) {
                resized.recycle()
            }

            bitmap.recycle()
        }
    }

    private fun intersectionOverUnion(
        a: Detection,
        b: Detection
    ): Float {

        val left = max(a.x1, b.x1)
        val top = max(a.y1, b.y1)

        val right = min(a.x2, b.x2)
        val bottom = min(a.y2, b.y2)

        val intersection =
            max(0f, right - left) *
                max(0f, bottom - top)

        val areaA =
            max(0f, a.x2 - a.x1) *
                max(0f, a.y2 - a.y1)

        val areaB =
            max(0f, b.x2 - b.x1) *
                max(0f, b.y2 - b.y1)

        val union = areaA + areaB - intersection

        return if (union > 0f) {
            intersection / union
        } else {
            0f
        }
    }

    private fun applyNms(
        candidates: List<Detection>
    ): List<Detection> {

        val sorted = candidates.sortedByDescending {
            it.confidence
        }

        val selected = mutableListOf<Detection>()

        for (candidate in sorted) {

            val duplicate = selected.any {
                it.classId == candidate.classId &&
                    intersectionOverUnion(
                        it,
                        candidate
                    ) > IOU_THRESHOLD
            }

            if (!duplicate) {
                selected.add(candidate)
            }

            if (selected.size >= MAX_DETECTIONS) {
                break
            }
        }

        return selected
    }

    private fun postprocess(
        output: FloatArray
    ): List<Detection> {

        val candidates = mutableListOf<Detection>()

        for (i in 0 until PREDICTIONS) {

            var bestClass = -1
            var bestConfidence = 0f

            for (classId in LABELS.indices) {

                val confidence =
                    output[
                        (4 + classId) * PREDICTIONS + i
                    ]

                if (confidence > bestConfidence) {
                    bestConfidence = confidence
                    bestClass = classId
                }
            }

            if (
                bestClass < 0 ||
                bestConfidence <= CONFIDENCE_THRESHOLD
            ) {
                continue
            }

            // LiteRT exports normalized XYWH coordinates.
            // Convert them to pixels in the model input.

            val centerX =
                output[i] * IMAGE_SIZE

            val centerY =
                output[PREDICTIONS + i] * IMAGE_SIZE

            val width =
                output[2 * PREDICTIONS + i] * IMAGE_SIZE

            val height =
                output[3 * PREDICTIONS + i] * IMAGE_SIZE

            if (width <= 0f || height <= 0f) {
                continue
            }

            candidates.add(
                Detection(
                    classId = bestClass,
                    confidence = bestConfidence,
                    x1 = centerX - width / 2f,
                    y1 = centerY - height / 2f,
                    x2 = centerX + width / 2f,
                    y2 = centerY + height / 2f
                )
            )
        }

        return applyNms(candidates)
    }

    fun detectImage(
        bytes: ByteArray
    ): Map<String, Any> {

        val start = SystemClock.elapsedRealtime()

        val prepared = preprocess(bytes)

        val inference = runInference(
            prepared.input
        )

        val detections = postprocess(
            inference.output
        )

        val mappedDetections = detections.map {

            // Undo letterboxing and return normalized
            // coordinates relative to the source image.

            val x1 = (
                (it.x1 - prepared.padX) /
                    prepared.scaleX / prepared.width
                ).coerceIn(0f, 1f)

            val y1 = (
                (it.y1 - prepared.padY) /
                    prepared.scaleY / prepared.height
                ).coerceIn(0f, 1f)

            val x2 = (
                (it.x2 - prepared.padX) /
                    prepared.scaleX / prepared.width
                ).coerceIn(0f, 1f)

            val y2 = (
                (it.y2 - prepared.padY) /
                    prepared.scaleY / prepared.height
                ).coerceIn(0f, 1f)

            mapOf(
                "classId" to it.classId,
                "name" to LABELS[it.classId],
                "confidence" to it.confidence.toDouble(),
                "box" to listOf(
                    x1.toDouble(),
                    y1.toDouble(),
                    x2.toDouble(),
                    y2.toDouble()
                )
            )
        }.filter { detection ->
            val box = detection["box"] as List<*>

            (box[2] as Double) > (box[0] as Double) &&
                (box[3] as Double) > (box[1] as Double)
        }

        val ingredients = mappedDetections.map {
            it["name"] as String
        }.distinct()

        return mapOf(
            "success" to true,
            "model" to MODEL_NAME,
            "device" to "Android CPU",
            "ingredients" to ingredients,
            "detections" to mappedDetections,
            "detectionCount" to mappedDetections.size,
            "inferenceMs" to inference.inferenceMs,
            "totalMs" to (
                SystemClock.elapsedRealtime() - start
            )
        )
    }
}