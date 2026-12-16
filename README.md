# MomEase: Smart Pregnancy Monitoring and Support System for Private Maternity Clinics

MomEase is a Flutter-based pregnancy monitoring and support system developed as a Final Year Project. It supports mobile and web workflows for pregnancy care, wearable health monitoring, caregiver communication and clinic management.

## Technology Stack

- Flutter and Dart — application development
- Samsung Health and Samsung Galaxy Watch — wearable health data
- Supabase — authentication, database, storage and backend functions
- Python and scikit-learn — offline Isolation Forest model training

## Getting Started

### Prerequisites

- Flutter SDK and Dart SDK
- Android SDK and a configured Android development environment
- Access to the configured MomEase backend
- A compatible Android phone and Samsung Health setup for automatic wearable monitoring

### Running the Mobile Application

From the mobile project root, run:

```bash
flutter doctor
flutter pub get
flutter analyze
flutter run
```

Select the Android device when prompted. The wearable monitoring workflow requires the relevant Samsung Health permissions and available synchronised measurements. Backend and external service configuration must be available for integrated features. Do not commit private credentials or service secrets to the source repository.

## Wearable Health Monitoring and Risk Screening

The primary monitoring pathway retrieves actual wearable measurements through Samsung Health. Manual Input Mode provides controlled inputs for testing and demonstrations using the same anomaly detection and risk scoring logic.

Three independent Isolation Forest models evaluate heart rate, sleep duration and daily step count. The combined number of anomaly flags determines the displayed screening level:

| Anomaly flags | Screening level |
| --- | --- |
| 0 | Normal |
| 1 or 2 | Moderate Risk |
| 3 | High Risk |
| Missing or invalid required input | Insufficient Data |

Manual High Risk test notifications are labelled as test alerts. Automatic wearable screening does not send live medical alerts. The user-initiated emergency SOS workflow remains separate.

## PMData Model Training

### Dataset and Configuration

The models were trained using the four-part PMData ZIP archive, combined without modification.

| Parameter | Configuration |
| --- | --- |
| Algorithm | Isolation Forest |
| Number of models | 3 independent univariate models |
| Number of estimators | 100 per model |
| Contamination | 0.05 |
| Random state | 42 |
| Participant split | 12 training participants, 4 holdout participants (75:25) |

The split is participant-disjoint, not an 80:20 row-level split.

### Data Preparation

- **Heart rate:** Retain the last valid reading per recorded hour.
- **Sleep duration:** Retain the last main sleep ending on each day, using `minutesAsleep`.
- **Daily steps:** Sum observed minute records, resolving duplicates by retaining the maximum value. Exclude the first and last observed days and require at least 18 distinct hours with heart-rate observations.

The heart-rate coverage criterion is an indirect proxy for device usage and does not establish complete daily step totals. Missing minutes are not imputed.

### Model Deployment and Verification

The trained models' integer prediction intervals are exported to Dart for local inference. The exported intervals were compared with the Python model predictions over all supported integer values, with no mismatches reported.

The PMData model update introduces no new Flutter dependencies or database changes.

## Software Testing

The project testing results recorded in the FYP report are:

| Testing category | Passed |
| --- | --- |
| Automated unit tests | 9/9 |
| Integration testing items | 13/13 |
| Functional test cases | 103/103 |
| Functional test steps | 357/357 |

The automated unit tests can be executed from the mobile project root, provided the test file is included:

```bash
flutter test test/chapter5_unit_test.dart --reporter expanded
```

The unit tests cover risk classification, health indicator boundaries, invalid and missing inputs, pregnancy stage calculation and educational resource link validation. The developer's recorded execution result was `All tests passed!`.

## Model Limitations

- PMData is a general wearable dataset, not a pregnancy-specific clinical cohort.
- Anomaly flags and combined screening scores are not clinical predictions or diagnoses.
- Differences between Fitbit and Samsung wearable measurements remain unvalidated.
- Holdout anomaly fractions do not represent accuracy, sensitivity or clinical validation.
- Software test pass rates do not establish clinical effectiveness.

MomEase is intended to support pregnancy monitoring and care coordination, not replace professional medical advice.

## Resources

- [Flutter documentation](https://docs.flutter.dev/)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)
- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Flutter introductory codelab](https://docs.flutter.dev/get-started/codelab)
