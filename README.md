# VitalAI: Intelligent Disease Prediction & Clinical Triage System

VitalAI is a dual-AI medical decision-support application built for the **AI Lab Project**, demonstrating the meaningful integration of **Machine Learning (Self-Written Multinomial Naive Bayes)** and **Logic-Based Reasoning (Forward-Chaining First-Order Logic Expert System)** behind a **FastAPI** backend and a responsive **React + Vite + TypeScript + Tailwind CSS + GSAP** clinical app for Web/PWA (including iPhone Safari Home Screen install), Windows Desktop (Tauri v2), Android (Capacitor), and iOS (Capacitor + GitHub Actions macOS `.ipa`).

- **Live Backend API (Render):** `https://vitalai-i5fb.onrender.com` (`/health`, `/docs`)
- **Frontend Hosting (Cloudflare Workers):** Static SPA served via `presentation/wrangler.jsonc` with a 10-minute Cron keep-alive trigger in `presentation/worker.ts`

> **Medical Disclaimer:** VitalAI is an academic clinical decision-support prototype. It does not provide medical advice and does not replace evaluation by a licensed physician.

---

## System Architecture

```mermaid
flowchart LR
    UI["React + Vite + TS + Tailwind PWA (Light & Dark Themes)"] -->|"POST /parse-symptoms (Optional)"| PARSER["Free-Text Parser (LLM or Local Fallback)"]
    PARSER -->|"Canonical Keys"| UI
    UI -->|"POST /predict / /export-docx"| API["FastAPI REST Service"]
    API -->|"Normalize + Resolve Aliases"| ML["AI 1: Self-Written Multinomial NB (NumPy)"]
    ML -->|"Top-K Posteriors, Entropy, Margin, Symptom Lift"| ES["AI 2: Forward-Chaining FOL Expert System"]
    API -->|"Raw Symptoms + Red Flags"| ES
    ES -->|"Urgency, Specialist, Actions, Proof Trace"| API
    ML -->|"Per-Disease Reasoning & Alternative Causes"| API
    API --> UI
```

### How Everything Works Together

1. **Input Normalization, Clinical Alias Resolution & Free-Text Parsing (`domain/ml/symptom_aliases.py`, `symptom_parser.py`):**
   - Patient inputs (`["Chest Pain", "dyspnea", "diaphoresis"]`) are normalized and mapped via a conflict-free clinical synonym and US/UK spelling dictionary (`dyspnea` / `shortness of breath` $\rightarrow$ `breathlessness`, `diarrhea` $\rightarrow$ `diarrhoea`, `dysuria` $\rightarrow$ `burning_micturition`, `swollen extremities` $\rightarrow$ `swollen_extremeties`, etc.) onto the **131 canonical symptom features** without altering model weights, organized across **6 clinical body-system categories**.
   - **Bulk Free-Text / Optional AI Translator:** Clinicians can paste a quick list or clinical note; `parse_symptoms_smart` optionally calls **Gemini, Groq, or OpenAI** (strictly constrained to return only valid canonical keys from the 131 features) or falls back automatically to an offline negation-aware local synonym/fuzzy parser (`cutoff=0.87`).
2. **AI Component 1 — Self-Written Multinomial Naive Bayes (`domain/ml/naive_bayes.py`):**
   - Implemented from scratch in **NumPy** using log-priors $\log P(c_k)$, Laplace-smoothed likelihoods ($\alpha = 0.1$), and numerically stable **log-sum-exp** posterior calibration.
   - Outputs top-$K$ disease probabilities across **41 conditions**, normalized Shannon entropy, confidence margin, per-symptom log-likelihood contributions, discriminating follow-up symptoms, **matched supporting vs. unreported hallmark symptoms**, and **other possible diseases sharing the reported symptoms**.
3. **AI Component 2 — Forward-Chaining FOL Expert System (`domain/logic/expert_system.py`, `knowledge_base.py`):**
   - Asserts both raw symptoms (`HasSymptom(s)`, `SymptomCount(n)`), clinical context (`OnsetSpeed`, `PatientAge`, `HasComorbidity`, `HasAllergy`, `HasContraindication`), and ML outputs (`PredictedDisease(d, p)`, `CandidateDisease(d, p)`, `ConfidenceMargin(m)`) into a set-backed `WorkingMemory`.
   - Executes **17 First-Order Logic rules (`R1`–`R14`, `R16`–`R18`)** iteratively until a fixpoint:
     - **Red-Flag Overrides (`R2`–`R7`):** Escalates cardiac (`chest_pain` + `breathlessness`/`sweating`/`palpitations`), acute stroke, critical organ crisis, meningeal triad, hemoptysis, and severe dehydration to `Critical`/`High` urgency regardless of benign top-1 ML predictions.
     - **Uncertainty & Multi-Hop Differential Safety (`R8`–`R10`):** Flags ambiguous or single-symptom inputs and escalates urgency when a plausible runner-up candidate (`p >= 0.15`) carries higher clinical severity.
     - **Infection Control & Resolution (`R11`–`R14`):** Emits communicable precautions, resolves maximum urgency along `Low < Moderate < High < Critical`, and produces an auditable step-by-step **Inference Proof Trace**.
4. **FastAPI REST Backend & Word Consultation Sheet Export (`application/app.py`, `schemas.py`, `docx_export.py`):**
   - Bridges the ML, parser, and Expert System engines over CORS-enabled JSON endpoints (`/health`, `/symptoms`, `/parse-symptoms`, `/predict`, `/export-docx`, `/metrics`), rejecting empty inputs (`HTTP 422`) and unrecognized symptom keys (`HTTP 400`).
   - `build_consultation_docx` generates a single-page **`.docx` consultation & prescription sheet** with a compact VitalAI triage summary at the top (~30% of the page) and open blank boxes (~70%) for handwritten investigations/lab tests, `Rx` medications, and clinical follow-up notes.
5. **Responsive React + Vite + TypeScript + Tailwind PWA (`presentation/`):**
   - Light & Dark zero-purple clinical workspace for both PC and mobile (installable PWA via `manifest.webmanifest`) with body-system category filter pills, search-driven symptom chips with keyboard shortcuts (`Enter`, `Ctrl+Enter`, `Esc`), 7 one-click clinical presets, hybrid Live Web Speech / Offline `MediaRecorder` voice dictation, 1-tap **BP & Medical History** quick intake + collapsible Demographics/Chronology/Safety details, `"Paste note / bulk list"` extractor, **Undo Clear** toast, in-session **Recent** strip, persistent **History Drawer**, **Copy Note**, **Print Report**, **Download Word (.docx)**, clickable follow-up chips, and collapsed-by-default panels for `Other Possible Causes` and `Rule Logic & Symptom Weights`.

---

## Dataset Engineering & Anti-Overfitting Verification

Trained on Kaggle's **"Disease Prediction Using Machine Learning"** (`data/datasets/Training.csv` and `data/datasets/Testing.csv`):
- **Schema Cleaning (`data/data_loader.py`):** Automatically strips empty `Unnamed:*` trailing columns, normalizes disease/symptom whitespace, and merges the raw CSV's all-zero `fluid_overload` column with `fluid_overload.1` (which held all 114 positive `Alcoholic hepatitis` rows) via logical OR — yielding **131 clean active symptom features** across **41 balanced diseases** (`4,920` training rows, `120`/class).
- **Duplicate-Leakage Audit:** `4,616 / 4,920` training rows (`93.82%`) are exact duplicates leaving **304 unique symptom patterns** (`5–10`/disease), and **all `41 / 41` `Testing.csv` vectors appear verbatim in `Training.csv`**. To test true generalization rather than memorization, `evaluate_model.py` runs **Deduplicated Stratified 5-Fold Cross-Validation** on the 304 unique patterns plus **Symptom-Dropout & Random Noise Stress Tests**.

| Model | Train Acc (`4,920`) | Official Test (`41`) | Deduplicated 5-Fold CV (`304` unique) | Gen. Gap | Out-of-Fold Noisy CV (`20%` drop + `2%` noise) | Perturbed Test (`20%` drop + `1%` noise) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **`MultinomialNB (alpha=0.1)` (Saved)** | `100.00%` | `100.00%` | **`100.00%`** (`log_loss=0.0121`) | `0.0000` | **`97.08%`** | `98.05%` |
| `BernoulliNB (alpha=0.25)` | `100.00%` | `100.00%` | `100.00%` (`log_loss=0.0013`) | `0.0000` | `96.76%` | `98.54%` |
| `CosineKNN (k=5)` | `99.88%` | `100.00%` | `100.00%` (`log_loss=0.0208`) | `-0.0025` | `96.39%` | `98.54%` |

*(Evaluation plots and metrics are stored in `data/artifacts/alpha_tuning_curve.png`, `confusion_matrix.png`, `model_comparison.png`, `evaluation_report.json`, and `training_summary.json`.)*

---

## Project Structure

```text
VitalAI/
├── presentation/                  # Layer 1: Presentation UI (React + Vite + TypeScript + Tailwind PWA)
│   ├── index.html
│   ├── package.json
│   ├── tsconfig.json
│   ├── vite.config.ts
│   ├── wrangler.jsonc             # Cloudflare Workers static assets + 10-min cron
│   ├── worker.ts                  # Edge SPA handler + Render keep-alive ping
│   ├── capacitor.config.ts        # Android & iOS mobile wrapper config
│   ├── android/                   # Capacitor Android project (app-debug.apk)
│   ├── ios/                       # Capacitor iOS Xcode project (SPM, built via GitHub Actions on macOS)
│   ├── src-tauri/                 # Tauri v2 Windows desktop project (.exe)
│   ├── public/
│   │   ├── favicon.svg
│   │   ├── apple-touch-icon.png   # 180x180 iPhone Safari Home Screen icon
│   │   ├── icon-512.png
│   │   └── manifest.webmanifest
│   └── src/
│       ├── main.tsx
│       ├── index.css
│       ├── App.tsx
│       ├── types/triage.ts
│       ├── services/
│       │   ├── api.ts
│       │   ├── voice.ts
│       │   └── export.ts
│       └── components/
│           ├── Header.tsx
│           ├── ClinicalContextPanel.tsx
│           ├── SymptomSelector.tsx
│           ├── TriageResultPanel.tsx
│           ├── HistoryDrawer.tsx
│           ├── SettingsModal.tsx
│           ├── MetricsModal.tsx
│           ├── ExportDocxModal.tsx
│           └── Toast.tsx
├── application/                   # Layer 2: Application / API Layer (FastAPI)
│   ├── schemas.py                 # Pydantic v2 validation & alias-resolving schemas
│   ├── docx_export.py             # Pure-Python single-page OpenXML (.docx) note generator
│   ├── app.py                     # FastAPI service (/health, /symptoms, /parse-symptoms, /predict, /export-docx, /metrics, /history)
│   └── healthcheck.py             # TCP port & /health readiness helper for launcher
├── domain/                        # Layer 3: Domain / Core AI Layer
│   ├── ml/
│   │   ├── symptom_aliases.py     # Clinical synonym, US/UK spelling, body-system groups & alias map
│   │   ├── symptom_parser.py      # Free-text / optional LLM translator + local negation fallback
│   │   ├── voice_transcriber.py   # Gemini Audio API speech-to-text transcriber
│   │   ├── naive_bayes.py         # Self-written NumPy Multinomial & Bernoulli Naive Bayes
│   │   ├── knn_baseline.py        # Self-written NumPy Cosine-Similarity KNN baseline
│   │   ├── evaluate_model.py      # Alpha sweep, deduplicated CV, dropout stress tests, plots
│   │   └── train_model.py         # CLI model training + overfitting audit gate
│   └── logic/
│       ├── knowledge_base.py      # 41-disease clinical ontology & severity lattice
│       └── expert_system.py       # 17-rule Forward-Chaining FOL inference engine
├── data/                          # Layer 4: Data / Persistence Layer
│   ├── data_loader.py             # CSV cleaning, column merge, deduplication, stratified K-fold
│   ├── history_repository.py      # JSON file-backed consultation history repository
│   ├── datasets/                  # Kaggle Training.csv, Testing.csv & schema README
│   ├── artifacts/                 # Saved nb_model.npz, metadata, metrics & evaluation plots
│   └── storage/                   # Runtime consultation_history.json storage
├── tests/                         # Pytest unit, parser, rule-validation & FastAPI integration suite
├── docs/
│   ├── system_architecture.jpg    # 4-layer neuro-symbolic architecture diagram
│   └── Viva_Guide.md              # Exam & viva preparation guide
├── .env.example                   # Optional GEMINI_API_KEY / GROQ_API_KEY / OPENAI_API_KEY template
├── run_vitalai.bat                # One-click Windows launcher
├── requirements.txt
└── pytest.ini
```

---

## Quick Start

### Option 1: One-Click Windows Launcher
Double-click `run_vitalai.bat` or run from terminal:
```bat
run_vitalai.bat
run_vitalai.bat desktop
```
- Default launches FastAPI (`http://127.0.0.1:8000`) and the React + Vite web/PWA app (`http://localhost:5173`, also reachable on your mobile phone over LAN).
- `desktop` launches the native **Tauri v2** Windows desktop window alongside FastAPI.

### Option 2: Manual Setup

#### 1. Python Backend & ML Training
```powershell
pip install -r requirements.txt

# Optional: enable AI free-text symptom translation (works offline without this)
copy .env.example .env
# Then add ONE of GEMINI_API_KEY, GROQ_API_KEY, or OPENAI_API_KEY inside .env

# Optional: re-run training & anti-overfitting evaluation
python -m domain.ml.train_model --data-dir data/datasets --model-type multinomial --alpha 0.1

# Start FastAPI server (http://127.0.0.1:8000/docs)
python -m uvicorn application.app:app --host 127.0.0.1 --port 8000
```

#### 2. Presentation Layer — Web/PWA, Windows Desktop (Tauri v2), Android & iOS (Capacitor)
```powershell
cd presentation
npm install

# Web / PWA (PC, Android & iPhone Safari "Add to Home Screen")
npm run dev

# Native Windows Desktop App (Tauri v2 — Rust + WebView2)
npm run desktop:dev
$env:VITE_API_URL="https://vitalai-i5fb.onrender.com"; npx tauri build --no-bundle

# Native Android Mobile App (Capacitor)
$env:VITE_API_URL="https://vitalai-i5fb.onrender.com"; npm run build; npx cap copy android
cd android; .\gradlew.bat assembleDebug
# or open in Android Studio: npm run mobile:open

# Native iOS App (Capacitor Xcode project — requires macOS or GitHub Actions)
# Locally on macOS: npm run ios:sync; npm run ios:open
# On Windows: push a tag or trigger .github/workflows/build-ios.yml in GitHub Actions
# to compile an unsigned VitalAI-iOS.ipa (attached automatically on published releases).
```
*(In Android Emulator, default API URL is `http://10.0.2.2:8000` unless `VITE_API_URL` is baked in at build time; iOS Simulator and desktop default to `http://127.0.0.1:8000`. When built with `VITE_API_URL`, the `.exe`, `.apk`, and `.ipa` connect directly to the live Render backend from any network.)*

---

## API Reference

- `GET /health` — Server status, loaded model type, feature count (`131`), disease count (`41`), and `llm_translator_configured` / `llm_provider`.
- `GET /symptoms?q=dyspnea` — Canonical symptom list with display names, body-system `category`, and searchable clinical aliases.
- `POST /parse-symptoms` — Accepts `{"text": "patient c/o SOB, diaphoresis, no fever"}` (with optional `provider` / `api_key`) and maps free-text clinical notes onto canonical symptom keys, returning `matched_symptoms`, `unmapped_terms`, `negated_terms`, and parser `mode` (`llm:*` or `local_fallback`).
- `POST /predict` — Accepts `{"symptoms": ["Chest Pain", "dyspnea", "sweating"], "top_k": 3}` and returns top candidates with reasoning summaries, alternative causes, per-symptom causes, follow-up differentiating symptoms, Expert System triage outcome, and rule inference trace.
- `POST /export-docx` — Accepts the same symptom payload plus optional `patient_name` and streams a single-page `.docx` consultation & prescription worksheet (`vitalai_consultation_note.docx`) ready for handwritten investigations, `Rx`, and follow-up notes.
- `GET /metrics?compact=true` — Returns dataset diagnostics and 3-model evaluation comparison.

---

## Running Tests

```powershell
# Backend ML, parser, Expert System rule validation & FastAPI tests (28 tests)
python -m pytest -v tests/

# Presentation layer typecheck & production build
cd presentation
npx tsc --noEmit
npm run build
```

---

## Academic Deliverables & Team Division

- System architecture diagram: [`docs/system_architecture.jpg`](docs/system_architecture.jpg)
- Viva & exam study sheet: [`docs/Viva_Guide.md`](docs/Viva_Guide.md)
- **Member 1 (Abdul Hadi — AI/ML Lead):** Data cleaning, self-written Naive Bayes & KNN comparison, deduplicated CV & dropout evaluation.
- **Member 2 (Logic & Triage Engineer):** 41-disease clinical KB, Forward-Chaining FOL rules, rule validation tests.
- **Member 3 (Backend & API Integration):** FastAPI endpoints, clinical alias mapping, error handling & reasoning aggregation.
- **Member 4 (Frontend UI & Documentation):** Responsive React + Vite + TypeScript + Tailwind PWA, ethical analysis & report compilation.
