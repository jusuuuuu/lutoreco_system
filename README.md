# LutoReco

### Filipino Dish Recommendation System Using YOLO-Based Ingredient Detection

![Flutter](https://img.shields.io/badge/Flutter-Frontend-02569B?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-Language-0175C2?logo=dart)
![Python](https://img.shields.io/badge/Python-Backend-3776AB?logo=python)
![FastAPI](https://img.shields.io/badge/FastAPI-REST%20API-009688?logo=fastapi)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Database-4169E1?logo=postgresql)
![YOLO](https://img.shields.io/badge/YOLO-Ingredient%20Detection-43A047)
![Platform](https://img.shields.io/badge/Platform-Web%20%7C%20Android-green)

LutoReco is an intelligent Filipino dish recommendation system
that helps users discover meals based on their available ingredients.

The system integrates computer vision, ingredient matching, and
recipe recommendation techniques to identify ingredients from images
and suggest relevant Filipino dishes.

LutoReco provides a responsive web application and an Android
mobile application using a shared Flutter codebase.

## Live Application

| Service | Access |
| --- | --- |
| Web Application | [Open LutoReco](https://lutoreco-system.pages.dev) |
| Backend Health | [API Status](https://lutoreco-system.onrender.com/health) |
| Mobile Application | Android release APK |
| Source Code | Main branch of this repository |

## Table of Contents

- [Project Overview](#project-overview)
- [Project Objectives](#project-objectives)
- [Target Users](#target-users)
- [System Features](#system-features)
- [Technology Stack](#technology-stack)
- [System Architecture](#system-architecture)
- [Ingredient Detection](#ingredient-detection)
- [Recommendation Process](#recommendation-process)
- [Model Evaluation](#model-evaluation)
- [Repository Structure](#repository-structure)
- [Database](#database)
- [Installation and Local Development](#installation-and-local-development)
- [Production Build](#production-build)
- [Deployment](#deployment)
- [Testing and Verification](#testing-and-verification)
- [Security and Privacy](#security-and-privacy)
- [System Limitations](#system-limitations)
- [Development Team](#development-team)

## Project Overview

Preparing meals using available ingredients can be challenging,
particularly for students and home cooks who have limited time,
resources, or cooking experience.

LutoReco addresses this problem by allowing users to capture or
upload ingredient images, automatically identify supported
ingredients, and receive relevant Filipino dish recommendations.

Users can also manually adjust the detected ingredients before
generating recommendations and explore the ingredients and cooking
procedures of their selected dishes.

The system combines YOLO-based object detection with ingredient
matching and recipe recommendation techniques.

## Project Objectives

The project aims to:

- Develop a web and mobile Filipino dish recommendation system.
- Integrate a trained YOLO model for ingredient recognition.
- Achieve at least 80% mAP@0.50 for ingredient detection.
- Recommend Filipino dishes based on available ingredients.
- Provide recipe ingredients and cooking procedures.
- Maintain persistent favorites and ingredient scan history.
- Provide secure account management and administrative features.
- Evaluate the functionality and usability of the system.

## Target Users

| User | Description |
| --- | --- |
| Students | Users seeking practical meal ideas using available ingredients. |
| Home Cooks | Users looking for Filipino dishes to prepare at home. |
| Administrators | Authorized personnel responsible for managing users and recipe information. |

## System Features

### User Features

- Account registration with email OTP verification
- Secure login and CAPTCHA verification
- Forgot-password recovery using email OTP
- Change password
- Persistent login sessions
- Automatic logout after one hour of inactivity
- Camera-based ingredient scanning
- Image upload and multiple-image scanning
- Automatic ingredient detection
- Manual ingredient addition and removal
- Filipino dish recommendations
- Recipe ingredients and cooking procedures
- Food and meal-time preferences
- Persistent favorite dishes
- Persistent ingredient scan history
- User profile management
- Light and dark modes
- Responsive web and mobile interfaces

### Administrator Features

- Administrator dashboard
- User account management
- User banning and unbanning
- User account deletion with confirmation
- Filipino recipe management
- Recipe creation and editing
- Recipe image management
- Administrator account security
- Role-based access control

### Website Features

- Browser-based YOLO inference using ONNX
- Responsive desktop and mobile layouts
- Camera and image upload support
- Browser back and forward navigation
- Session restoration during page refresh
- Secure communication with the production API

### Android Features

- Native TensorFlow Lite ingredient detection
- Camera and gallery integration
- Embedded CAPTCHA verification
- Secure session storage
- Production API integration
- Standalone Android APK

## Technology Stack

| Technology | Purpose |
| --- | --- |
| Flutter | Cross-platform frontend development |
| Dart | Frontend programming language |
| Python | Backend and machine learning development |
| FastAPI | REST API framework |
| PostgreSQL | Relational database |
| SQLAlchemy | Database interaction and ORM |
| YOLO11n | Ingredient object detection |
| PyTorch | Model training and Python inference |
| TensorFlow Lite | Native Android inference |
| ONNX Runtime Web | Browser-based inference |
| Kotlin | Native Android integration |
| JavaScript | Browser model inference |
| TF-IDF | Recipe text representation |
| Cosine Similarity | Recipe relevance scoring |
| Google reCAPTCHA | CAPTCHA verification |
| Brevo | Production email and OTP delivery |
| Git and GitHub | Source code version control |

## System Architecture

```mermaid
flowchart TD
    A[Web Application - Flutter] --> B[ONNX Ingredient Detection]
    C[Android Application - Flutter] --> D[TensorFlow Lite Detection]

    B --> E[FastAPI Backend]
    D --> E

    E --> F[Authentication and Security]
    E --> G[Ingredient Matching]
    G --> H[Dish Recommendation Engine]

    E --> I[(PostgreSQL Database)]
    H --> I
    E --> J[Email OTP Service]
    E --> K[CAPTCHA Verification]

    H --> L[Recommended Filipino Dishes]
```

The frontend handles user interaction and performs ingredient
detection locally on supported web and Android platforms.

The backend handles authentication, authorization, ingredient
matching, recipe recommendations, and persistent user records.

PostgreSQL stores account information, ingredients, Filipino dishes,
recipe procedures, and related application records.

The web application and Android application communicate with the
backend through HTTPS API requests.

## Ingredient Detection

LutoReco uses a trained YOLO11n object detection model to recognize
ten supported ingredient classes.

| Class ID | Ingredient |
| --- | --- |
| 0 | Chicken |
| 1 | Pork |
| 2 | Beef |
| 3 | Milkfish |
| 4 | Tilapia |
| 5 | Shrimp |
| 6 | Egg |
| 7 | Eggplant |
| 8 | Sayote |
| 9 | Mung beans |

### Model Formats

| Platform | Model Format | File |
| --- | --- | --- |
| Python Backend | PyTorch | `models/best.pt` |
| Android | TensorFlow Lite | `android/app/src/main/assets/lutoreco_yolo.tflite` |
| Website | ONNX | `web/models/lutoreco_yolo.onnx` |

### Detection Configuration

| Parameter | Value |
| --- | --- |
| Model architecture | YOLO11n |
| Input image size | 416 x 416 |
| Number of classes | 10 |
| Detection confidence threshold | 0.40 |
| NMS IoU threshold | 0.70 |

Using local inference on the website and Android application helps
reduce the computational workload of the cloud backend.

## Recommendation Process

```mermaid
flowchart TD
    A[Capture or Upload Ingredient Images]
    A --> B[YOLO Ingredient Detection]
    B --> C[Review Detected Ingredients]
    C --> D[Manually Add or Remove Ingredients]
    D --> E[Submit Selected Ingredients]
    E --> F[Normalize and Match Ingredients]
    F --> G[Retrieve Relevant Filipino Dishes]
    G --> H[Rank by Ingredient Coverage and Relevance]
    H --> I[Apply Applicable User Preferences]
    I --> J[Display Recommended Dishes]
    J --> K[View Recipe Ingredients and Procedures]
```

The recommendation engine uses normalized ingredient matching,
TF-IDF text representation, and cosine similarity.

Recipes with greater coverage of the selected ingredients are
prioritized. Text similarity helps rank relevant recipes within
the matching process.

The matching logic also considers ingredient aliases, plural forms,
and selected alternative ingredient descriptions.

Recommendations are intended to provide relevant meal ideas.
A recommended dish may require additional ingredients that the user
does not currently have.

## Model Evaluation

### Dataset Distribution

The improved dataset contains 3,798 images, including positive
ingredient examples and negative images.

| Dataset | Images |
| --- | ---: |
| Training | 3,071 |
| Validation | 524 |
| Testing | 203 |
| Total | 3,798 |

### Detection Performance

| Metric | Result |
| --- | ---: |
| Peak validation mAP@0.50 | 90.70% |
| Peak validation mAP@0.50:0.95 | 74.76% |
| Test mAP@0.50 | 88.31% |
| Test mAP@0.50:0.95 | 70.87% |
| Test image-level precision | 97.85% |
| Test image-level recall | 94.79% |
| Test image-level F1-score | 96.30% |
| Test exact ingredient-set match | 94.58% |

The reported mAP@0.50 results exceed the project's target of 80%.

These measurements describe performance on the evaluated dataset.
They do not guarantee identical accuracy for every real-world image.

### Cross-Platform Model Consistency

The PyTorch, TensorFlow Lite, and ONNX models were compared using
23 selected test images representing all ten ingredient classes
and three negative images.

| Verification | Result |
| --- | --- |
| Matching ingredient predictions | 23/23 |
| Successful model comparisons | 46/46 |
| Cross-format agreement | 100% |
| Correct negative-image rejection | 9/9 across all formats |

Model agreement is not equivalent to detection accuracy.

Two sampled images produced the same incorrect result across all
three model formats: one beef image was classified as pork, and
one eggplant image was not detected.

The consistency evaluation therefore confirms agreement between
the exported models, while acknowledging their shared limitations.

## Repository Structure

```text
lutoreco_system/
|
|-- app/                     FastAPI backend
|   |-- main.py              API entry point
|   |-- database.py          Database connection
|   |-- models.py            Database models
|   |-- schemas.py           API data schemas
|   |-- recommender.py        Recommendation engine
|   |-- ingredient_matching.py
|   |-- production_security.py
|   |-- password_reset.py
|   |-- email_delivery.py
|   |-- session_activity.py
|   |-- saved_activity.py
|   |-- scan_storage.py
|
|-- lib/                     Flutter frontend
|   |-- main.dart
|   |-- api_client.dart
|   |-- app_navigation.dart
|   |-- login_page.dart
|   |-- register_page.dart
|   |-- dashboard_page.dart
|   |-- admin_dashboard_page.dart
|   |-- profile_page.dart
|   |-- history_page.dart
|   |-- favorites_page.dart
|   |-- results_page.dart
|   |-- recipe_page.dart
|   |-- web_yolo_engine.dart
|   |-- session_gate.dart
|
|-- android/                 Native Android integration
|-- web/                     Website and ONNX integration
|   |-- index.html
|   |-- lutoreco_yolo.js
|   |-- models/
|
|-- assets/                  Application resources
|-- models/                  PyTorch detection model
|-- migrations/              Database migration scripts
|-- data/                    Versioned recipe catalog
|-- scripts/                 Backend verification scripts
|-- tools/                   Automated validation tools
|-- test/                    Flutter automated tests
|-- linux/                   Linux platform configuration
|-- macos/                   macOS platform configuration
|-- windows/                 Windows platform configuration
|-- pubspec.yaml              Flutter dependencies
|-- pubspec.lock              Flutter dependency lockfile
|-- requirements-cloud.txt    Cloud backend dependencies
|-- .gitignore
|-- README.md
```

### Frontend

The main frontend source is located in `lib/`, with
platform-specific integrations in `web/` and `android/`.

### Backend

The main backend source is located in `app/`, supported by
database migrations, model assets, and Python dependencies.

### Testing Tools

The `tools/`, `scripts/`, and `test/` directories contain
development and verification utilities.

## Database

LutoReco uses PostgreSQL with the `lutoreco` database schema.

The database manages information related to:

- User accounts and roles
- Supported ingredients
- Filipino dishes
- Recipe ingredients and procedures
- Ingredient detection records
- Dish recommendations
- Scan history
- Favorite dishes
- Authentication and session records

The production recipe catalog contained 44 Filipino dishes at the
final deployment checkpoint on November 30, 2026.

A versioned recipe snapshot is available at:

`data/recipes/production_recipe_catalog.json`

This snapshot is not a complete database backup or an automatic
database synchronization mechanism.

Production records are stored in the Neon PostgreSQL database.

## Installation and Local Development

### Prerequisites

- Git
- Flutter SDK and Dart
- Python
- PostgreSQL
- Android SDK for Android development
- A compatible Java development environment
- VS Code or another suitable development environment
- Configured email and CAPTCHA services

Use the Flutter and Python dependency files included in the
repository to maintain compatible package versions.

### 1. Clone the Repository

```bash
git clone https://github.com/jusuuuuu/lutoreco_system.git
cd lutoreco_system
```

Repository access is required if the repository is private.

### 2. Configure the Backend

Create and activate a Python virtual environment.

For Windows PowerShell:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements-cloud.txt
```

The cloud dependency file supports the production backend.
Additional machine learning dependencies are required when
enabling server-side YOLO inference or model evaluation.

Configure the local environment for:

- PostgreSQL database connection
- Database schema
- Email delivery
- CAPTCHA verification
- Application security
- Allowed frontend origins
- Server-side inference settings

Obtain the required environment configuration from an authorized
project maintainer.

Never commit actual credentials or secret environment files.

Initialize a compatible PostgreSQL database and apply the required
database setup and migration scripts in their intended order.

Do not execute development migrations against the production
database without reviewing and backing up the database first.

### 3. Start the Backend

```bash
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Verify the backend health endpoint:

```text
http://127.0.0.1:8000/health
```

### 4. Configure the Flutter Frontend

```bash
flutter pub get
```

### 5. Run the Website Locally

Open a separate terminal:

```powershell
flutter run -d chrome "--dart-define=API_URL=http://127.0.0.1:8000"
```

For local authentication testing, ensure that the development
origin and hostname are permitted by the backend CORS and CAPTCHA
configuration.

### 6. Connect an Android Device

```bash
flutter devices
```

Connect a compatible Android device with USB debugging enabled,
or start an Android emulator.

Use the configured production API or an API address reachable
from the Android device. A physical Android device cannot use
the computer's localhost address directly.

## Production Build

### Build the Website

```powershell
flutter build web --release --base-href "/" "--dart-define=API_URL=https://lutoreco-system.onrender.com"
```

Website output:

```text
build/web/
```

Exclude development-only test pages from the deployment output.

Validate the generated build before uploading it.

```bash
python tools/verify_web_build.py
```

### Build the Android Application

```powershell
flutter build apk --release "--dart-define=API_URL=https://lutoreco-system.onrender.com"
```

APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

The APK should be signed using the project's authorized Android
signing configuration before distribution.

Keep private signing credentials outside version control.

## Deployment

| Component | Deployment Platform |
| --- | --- |
| Website Frontend | Cloudflare Pages |
| Backend API | Render |
| PostgreSQL Database | Neon |
| Source Code | GitHub |
| Mobile Application | Android APK |

The production backend is maintained from the GitHub `main` branch.

The Flutter website is compiled and uploaded to the existing
Cloudflare Pages project through Direct Upload.

The Android application communicates with the same production API
as the website.

The project uses free hosting services. Availability, resource
limits, and cold-start behavior depend on the hosting providers.

## Testing and Verification

### Flutter Code Analysis

```bash
flutter analyze
```

### Flutter Automated Tests

```bash
flutter test
```

### Detection Model Integrity

```bash
python tools/verify_detection_models.py
```

Verifies the SHA-256 checksums of the three trained model formats.

### Cross-Platform Detection Consistency

```bash
python tools/verify_detection_consistency.py --dataset /path/to/dataset
```

Requires the evaluation dataset and a compatible Python environment
with the necessary inference packages.

### Website Deployment Readiness

```bash
python tools/verify_web_readiness.py --require-tracked
```

### Backend Health Validator

```bash
python tools/verify_backend_health.py --self-test
python tools/verify_backend_health.py
```

### Website Build Validation

```bash
python tools/verify_web_build.py
```

### Public Deployment Smoke Testing

```bash
python tools/verify_public_deployment.py
```

The validation tools check model integrity, deployment prerequisites,
compiled assets, backend health, and public API connectivity.

These automated checks complement, but do not replace, functional
testing on actual browsers and Android devices.

## Security and Privacy

LutoReco implements security mechanisms including:

- Password hashing
- Email OTP verification
- CAPTCHA verification
- Role-based authorization
- Protected API endpoints
- Secure session management
- Automatic inactivity logout
- Password recovery and change-password mechanisms
- Input validation
- HTTPS production communication
- Environment-based secret management

Database credentials, private keys, email service credentials,
signing keys, private user uploads, and local environment files
must not be committed to GitHub.

Ingredient images and account records should be handled according
to the application's privacy policies and authorized purposes.

## System Limitations

- Automatic detection is limited to the ten trained ingredient classes.
- Detection accuracy may vary depending on lighting, image quality,
  ingredient appearance, occlusion, and camera position.
- Visually similar ingredients, such as raw beef and pork, may
  occasionally be misclassified.
- Recommended dishes may require additional ingredients.
- The recommendation catalog primarily focuses on Filipino dishes.
- Full application functionality requires internet connectivity.
- Free cloud hosting may introduce cold-start delays.
- Browser camera access requires a compatible browser and permission.
- Exported model consistency does not guarantee perfect detection.
- Ingredient substitution is outside the current project scope.

## Development Team

**Caraga State University**

College of Engineering and Information Technology

Bachelor of Science in Information Technology

BSIT 3B-1 | IT 110 - Web Systems

| Team Member |
| --- |
| Justin Montil |
| Mary Christine Bajao |
| Kiana Calyl Compra |

The project was developed collaboratively, covering frontend
development, backend integration, recipe information management,
ingredient detection, deployment, and system verification.

## Project Status

The source code has been consolidated into the `main` branch.

The production backend and website have been deployed using the
project's existing cloud infrastructure.

The final Android application build and complete production
runtime verification are part of the final release process.

## License and Usage

This repository contains an academic software project developed
for educational and research purposes.

No open-source license is granted unless a separate license
is explicitly provided by the project owners.

Third-party frameworks, libraries, models, and resources remain
subject to their respective licenses.

---

**LutoReco**

Discover Filipino dishes from the ingredients you already have.
