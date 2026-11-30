# Marela teacher Gemini proxy

Adult-only backend for Marela AI tools. The child Flutter app never calls Gemini.

## Setup

1. Get a Gemini API key from Google AI Studio.
2. Set it in the environment (do not commit it):

```powershell
$env:GEMINI_API_KEY = "YOUR_KEY"
cd server
dart pub get
dart run bin/server.dart
```

Default URL: `http://127.0.0.1:8787`

Optional: `GEMINI_MODEL` (default `gemini-2.5-flash`), `PORT` (default `8787`).

## Teacher app

```powershell
flutter run -t lib/teacher_main.dart
```

Or open **教師・支援者向けAIツール** from the child app settings after the adult confirmation dialog.
