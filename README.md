# Help Me Decide

An Android-first daily decision-making Flutter app powered by the **Gemini Decisions API (`gemini-decision-1`)**.

## Features (v0.2.0)

- **Footer Navigation (`Templates`, `Recent`, `Market`)**:
  - **Templates**: Pre-stored library of ready-to-use question templates (6 built-in templates) plus custom & JSON-imported templates, with search and filters. Tapping any template opens the dedicated decision runner.
  - **Recent**: Full history of decisions you have already run, with search, template filtering, image thumbnails, quick compare, quick share, and Undo-supported delete.
  - **Market**: Preview of community-created templates (sample data) that you can filter by category, try immediately, or save to your Templates tab.
- **Social Sharing**: Share calibrated decision outcomes directly to **WhatsApp**, **X (Twitter)**, **LinkedIn**, and **Facebook**, share a rendered visual result card via the native system share sheet, or copy a formatted summary.
- **Reusable Decision Templates**: Create, edit, reorder, and delete templates with **True / False** (`Yes` / `No`), **Multiple Options** (2–100 choices), or **Score Scale** plus optional priority criteria.
- **Media Modes**:
  - **Text** — Active (situation/context input).
  - **Picture** — Active (Android camera capture & gallery picker with JPEG compression, trim/crop, and optional text note).
  - **Audio** & **Video** — Disabled in v0.2.0 (greyed out with a `Not available` badge).
- **Calibrated Probabilities**: Evaluates choices in a single forward pass via `POST https://generativelanguage.googleapis.com/v1beta/decisions` (`gemini-decision-1`) and displays the winning choice alongside animated ranked probability bars.
- **Storage Preference**:
  - **Local Storage (Default)**: Powered by Hive on-device, pre-seeded on first launch with 6 pre-stored templates.
  - **Firebase Cloud Sync (Optional)**: Toggle on anytime from the Storage settings sheet in the top bar (guarded so the app runs offline even before `google-services.json` is added).

## Running on Chrome (Web) or Android

1. Open `.env` (git-ignored) and paste your Gemini API key into `GEMINI_API_KEY`.
2. Run on Chrome immediately:

```bash
flutter run -d chrome --dart-define-from-file=.env
```

Or run on a connected Android device/emulator:

```bash
flutter run --dart-define-from-file=.env
```

Or pass the key inline:

```bash
flutter run -d chrome --dart-define=GEMINI_API_KEY=your_api_key_here
```

## Importing Questions via JSON

In **New Template** (or from the **JSON** button on the Home screen), you can load a `.json` file or paste JSON directly (see [sample_questions.json](sample_questions.json)):

```json
{
  "model": "gemini-decision-1",
  "input": "Evaluate the uploaded portrait image.",
  "questions": {
    "has_face": {
      "type": "noul",
      "instructions": "Does the input contain a clearly visible human face?"
    },
    "expression": {
      "type": "choice",
      "instructions": "If a face is visible, choose the closest facial expression. Otherwise choose not_applicable.",
      "criteria": {
        "smiling": "Mouth is clearly upturned into a smile.",
        "neutral": "Expression is calm or unsmiling.",
        "not_applicable": "No human face is visible."
      }
    },
    "visibility_quality": {
      "type": "score",
      "instructions": "Rate how clearly the face is lit, unoccluded, and in focus.",
      "criteria": [
        "Poor or occluded",
        "Moderate clarity",
        "Sharp and well-lit"
      ]
    }
  }
}
```

## Optional Firebase Sync Setup

1. Create an Android app in Firebase Console with application ID `com.helpmedecide.help_me_decide`.
2. Enable **Anonymous Authentication** (and/or Google Auth) and **Cloud Firestore**.
3. Place `google-services.json` in `android/app/google-services.json`.
4. Open the Storage sheet in the app's top bar and switch to **Firebase Cloud Sync**.
