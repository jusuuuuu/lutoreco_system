(() => {
    "use strict";

    const IMAGE_SIZE = 416;
    const PREDICTIONS = 3549;
    const OUTPUT_CHANNELS = 14;
    const CONFIDENCE = 0.40;
    const IOU_THRESHOLD = 0.70;
    const MAX_DETECTIONS = 300;

    const LABELS = [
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
    ];

    const RUNTIME_URL =
        "https://cdn.jsdelivr.net/npm/" +
        "onnxruntime-web@1.31.1/dist/";

    const SCRIPT_URL =
        document.currentScript.src;

    const MODEL_URL = new URL(
        "models/lutoreco_yolo.onnx",
        SCRIPT_URL
    ).href;

    let runtimePromise = null;
    let sessionPromise = null;

    function loadRuntime() {
        if (!runtimePromise) {
            runtimePromise = new Promise(
                (resolve, reject) => {
                    const script =
                        document.createElement("script");

                    script.src =
                        RUNTIME_URL + "ort.min.js";

                    script.async = true;

                    script.onload = () => {
                        if (!globalThis.ort) {
                            script.remove();
                            reject(new Error(
                                "ONNX Runtime unavailable."
                            ));
                            return;
                        }

                        const ort = globalThis.ort;

                        ort.env.wasm.numThreads = 1;
                        ort.env.wasm.proxy = false;
                        ort.env.wasm.wasmPaths =
                            RUNTIME_URL;

                        resolve(ort);
                    };

                    script.onerror = () => {
                        script.remove();

                        reject(new Error(
                            "Unable to load ONNX Runtime."
                        ));
                    };

                    document.head.appendChild(script);
                }
            ).catch(error => {
                runtimePromise = null;
                throw error;
            });
        }

        return runtimePromise;
    }

    function getSession() {
        if (!sessionPromise) {
            sessionPromise = (async () => {
                const ort = await loadRuntime();

                const session =
                    await ort.InferenceSession.create(
                        MODEL_URL,
                        {
                            executionProviders: ["wasm"],
                            graphOptimizationLevel: "all"
                        }
                    );

                if (
                    session.inputNames.length !== 1 ||
                    session.inputNames[0] !== "images" ||
                    session.outputNames.length !== 1 ||
                    session.outputNames[0] !== "output0"
                ) {
                    await session.release();

                    throw new Error(
                        "Unexpected ONNX model configuration."
                    );
                }

                return session;
            })().catch(error => {
                sessionPromise = null;
                throw error;
            });
        }

        return sessionPromise;
    }

    async function preprocess(bytes) {
        if (!(bytes instanceof Uint8Array)) {
            throw new TypeError(
                "Expected image bytes as Uint8Array."
            );
        }

        if (bytes.length === 0) {
            throw new Error("Empty image.");
        }

        const bitmap = await createImageBitmap(
            new Blob([bytes])
        );

        try {
            const scale = Math.min(
                IMAGE_SIZE / bitmap.width,
                IMAGE_SIZE / bitmap.height
            );

            const width = Math.max(
                1, Math.round(bitmap.width * scale)
            );

            const height = Math.max(
                1, Math.round(bitmap.height * scale)
            );

            const padX = Math.floor(
                (IMAGE_SIZE - width) / 2
            );

            const padY = Math.floor(
                (IMAGE_SIZE - height) / 2
            );

            const canvas =
                document.createElement("canvas");

            canvas.width = IMAGE_SIZE;
            canvas.height = IMAGE_SIZE;

            const ctx = canvas.getContext(
                "2d",
                { alpha: false }
            );

            if (!ctx) {
                throw new Error(
                    "Canvas is not available."
                );
            }

            ctx.fillStyle = "rgb(114,114,114)";

            ctx.fillRect(
                0, 0, IMAGE_SIZE, IMAGE_SIZE
            );

            ctx.imageSmoothingEnabled = true;

            ctx.drawImage(
                bitmap,
                padX,
                padY,
                width,
                height
            );

            const rgba = ctx.getImageData(
                0, 0, IMAGE_SIZE, IMAGE_SIZE
            ).data;

            const count = IMAGE_SIZE * IMAGE_SIZE;

            const input = new Float32Array(
                count * 3
            );

            for (let i = 0; i < count; i++) {
                input[i] =
                    rgba[i * 4] / 255;

                input[count + i] =
                    rgba[i * 4 + 1] / 255;

                input[count * 2 + i] =
                    rgba[i * 4 + 2] / 255;
            }

            return input;
        } finally {
            bitmap.close();
        }
    }

    function intersectionOverUnion(a, b) {
        const x1 = Math.max(a.x1, b.x1);
        const y1 = Math.max(a.y1, b.y1);

        const x2 = Math.min(a.x2, b.x2);
        const y2 = Math.min(a.y2, b.y2);

        const intersection =
            Math.max(0, x2 - x1) *
            Math.max(0, y2 - y1);

        const areaA =
            Math.max(0, a.x2 - a.x1) *
            Math.max(0, a.y2 - a.y1);

        const areaB =
            Math.max(0, b.x2 - b.x1) *
            Math.max(0, b.y2 - b.y1);

        const union =
            areaA + areaB - intersection;

        return union > 0
            ? intersection / union
            : 0;
    }

    function decode(output) {
        if (
            output.length !==
            OUTPUT_CHANNELS * PREDICTIONS
        ) {
            throw new Error(
                "Unexpected output tensor size."
            );
        }

        for (const value of output) {
            if (!Number.isFinite(value)) {
                throw new Error(
                    "Invalid model output."
                );
            }
        }

        const candidates = [];

        for (let i = 0; i < PREDICTIONS; i++) {
            let bestClass = -1;
            let bestConfidence = 0;

            for (
                let classId = 0;
                classId < LABELS.length;
                classId++
            ) {
                const score = output[
                    (4 + classId) * PREDICTIONS + i
                ];

                if (score > bestConfidence) {
                    bestClass = classId;
                    bestConfidence = score;
                }
            }

            if (
                bestClass < 0 ||
                bestConfidence <= CONFIDENCE ||
                bestConfidence > 1
            ) {
                continue;
            }

            const cx = output[i];

            const cy =
                output[PREDICTIONS + i];

            const width =
                output[2 * PREDICTIONS + i];

            const height =
                output[3 * PREDICTIONS + i];

            if (width <= 0 || height <= 0) {
                continue;
            }

            candidates.push({
                classId: bestClass,
                confidence: bestConfidence,
                x1: cx - width / 2,
                y1: cy - height / 2,
                x2: cx + width / 2,
                y2: cy + height / 2
            });
        }

        candidates.sort(
            (a, b) => b.confidence - a.confidence
        );

        const selected = [];

        for (const candidate of candidates) {
            const duplicate = selected.some(
                previous =>
                    previous.classId ===
                        candidate.classId &&
                    intersectionOverUnion(
                        previous,
                        candidate
                    ) > IOU_THRESHOLD
            );

            if (!duplicate) {
                selected.push(candidate);
            }

            if (
                selected.length >= MAX_DETECTIONS
            ) {
                break;
            }
        }

        const best = new Map();

        for (const detection of selected) {
            const name =
                LABELS[detection.classId];

            const previous =
                best.get(name) || 0;

            if (
                detection.confidence > previous
            ) {
                best.set(
                    name,
                    detection.confidence
                );
            }
        }

        return Array.from(
            best.entries(),
            ([name, confidence]) => ({
                name,
                confidence
            })
        );
    }

    async function detect(bytes) {
        const ort = await loadRuntime();
        const session = await getSession();

        const input = await preprocess(bytes);

        const tensor = new ort.Tensor(
            "float32",
            input,
            [1, 3, IMAGE_SIZE, IMAGE_SIZE]
        );

        const start = performance.now();

        let results;

        try {
            results = await session.run({
                images: tensor
            });

            const output = results.output0;

            if (
                !output ||
                output.dims.join(",") !==
                    "1,14,3549"
            ) {
                throw new Error(
                    "Unexpected output shape."
                );
            }

            const detections = decode(
                output.data
            );

            return {
                success: true,
                detections,
                inferenceMs:
                    performance.now() - start
            };
        } finally {
            tensor.dispose();

            if (results) {
                for (
                    const value of Object.values(
                        results
                    )
                ) {
                    value.dispose();
                }
            }
        }
    }

    globalThis.LutoRecoWebYolo = Object.freeze({
        initialize: async () => {
            await getSession();
            return true;
        },

        detect
    });

})();
