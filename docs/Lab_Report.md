# VitalAI: Intelligent Disease Prediction & Clinical Triage Decision-Support System

## AI Lab — Comprehensive Project Report

| Field | Details |
| :--- | :--- |
| **Course** | Artificial Intelligence Lab |
| **Project Title** | VitalAI: Intelligent Disease Prediction & Clinical Triage Decision-Support System |
| **Domain** | Healthcare / Clinical Decision Support & Emergency Triage |
| **Core AI Component 1 (Data-Based ML)** | Self-Written Multinomial Naive Bayes (NumPy) with Epidemiological Clinical Priors, Confirmed-Absent Negative Evidence & Shannon Information-Gain Active Questioning — benchmarked against Self-Written Bernoulli Naive Bayes & Distance-Weighted Cosine KNN (`k=5`) |
| **Core AI Component 2 (Logic-Based AI)** | Forward-Chaining First-Order Logic (FOL) Expert System (`18` Production Rules `R1`–`R18`, Monotonic Fixpoint Engine & Full Proof Trace) integrated with NEWS2 Physiological Early Warning Scoring |
| **Supporting Intake AI** | Gemini LLM Semantic Symptom Normalizer (Model Cascade + Anti-Hallucination Whitelist Guardrail + Deterministic Offline NLP Fallback) & Hybrid Voice-to-Text (`Web Speech API` + Offline `faster-whisper` `base.en` CPU INT8) |
| **Technology Stack** | Python 3.11, NumPy, Pandas, FastAPI, Pydantic v2, OpenXML (`.docx`), Flutter (Web / Desktop / Mobile), Pytest |
| **Repository** | `https://github.com/abdulhadi19306v10-oss/VitalAI` |

> **Academic & Clinical Disclaimer:** VitalAI is an academic Artificial Intelligence decision-support prototype developed for the AI Lab course. It does **not** provide medical diagnoses or medical advice and must **never** replace clinical evaluation by a licensed healthcare professional.

---

## Table of Contents

1. [Abstract](#1-abstract)
2. [Introduction](#2-introduction)
3. [Problem Statement](#3-problem-statement)
4. [Literature & Background](#4-literature--background)
5. [Methodology & System Architecture](#5-methodology--system-architecture)
6. [Algorithm Explanation](#6-algorithm-explanation)
7. [Results, Diagnostic Plots & System Demonstration](#7-results-diagnostic-plots--system-demonstration)
8. [Testing and Evaluation](#8-testing-and-evaluation)
9. [Ethical Considerations & Professional Practice](#9-ethical-considerations--professional-practice)
10. [Limitations](#10-limitations)
11. [Challenges Faced, Team Contributions & Rubric Alignment](#11-challenges-faced-team-contributions--rubric-alignment)
12. [Conclusion](#12-conclusion)
13. [References](#13-references)

---

## 1. Abstract

Rapid and safe clinical triage requires both **probabilistic reasoning under uncertainty** and **deterministic enforcement of medical safety rules**. Purely statistical classifiers can estimate disease probabilities across overlapping symptoms, yet they lack awareness of life-threatening red flags, abnormal vital signs, medication allergies, or single-symptom overreaction. Conversely, standalone rule-based expert systems struggle to scale across hundreds of partial, noisy symptom combinations.

**VitalAI** solves this problem through a **Neuro-Symbolic Clinical Triage Architecture** that meaningfully integrates two core Artificial Intelligence paradigms implemented from scratch in Python:

1. **Data-Based Machine Learning (Probabilistic AI):** A self-written **Multinomial Naive Bayes** classifier (`backend/ml/naive_bayes.py`) enhanced with Laplace smoothing ($\alpha = 0.1$), **Epidemiological Clinical Priors** across 41 diseases, **Bayesian Negative Evidence** for explicitly denied symptoms, **Normalized Shannon Entropy / Margin Uncertainty**, and **Diverse Shannon Information-Gain Active Questioning** (`POST /suggest-followups`), benchmarked against self-written **Bernoulli Naive Bayes** and **Cosine-Similarity Weighted KNN (`k=5`)** (`backend/ml/knn_baseline.py`).
2. **Logic-Based Reasoning (Symbolic AI):** A monotonic **Forward-Chaining First-Order Logic (FOL) Expert System** (`backend/logic/expert_system.py`) executing **18 production rules (`R1`–`R18`)** to a logical fixpoint over patient symptoms, ML posterior probabilities, uncertainty metrics, **NEWS2 physiological vital scores** (`backend/logic/news2.py`), symptom onset chronology, patient demographics/comorbidities, and drug allergies/contraindications — generating an auditable step-by-step **Inference Proof Trace**.

Auditing Kaggle's 4,920-row *"Disease Prediction Using Machine Learning"* dataset uncovered a broken duplicate feature (`fluid_overload` vs. `fluid_overload.1`) and **93.82% row duplication** (`304` unique patterns). After resolving both defects, our leak-free **Deduplicated 5-Fold Cross-Validation** achieves **100.00% accuracy (`0.0000` generalization gap)**, **100.00% official test accuracy** (`macro F1 = 1.0000`), **97.08% out-of-fold noisy CV accuracy** (20% symptom dropout + 2% false-positive noise), and **98.05% perturbed test accuracy** (`PASS_LOW_MISTAKE_NO_OVERFIT`). The integrated system is delivered via a FastAPI REST backend with **38 passing pytest tests** and a calm, low-cognitive-load **Flutter** clinical interface (Dark Mode default, voice dictation, live pre-triage follow-ups, persistent history, printable reports, and single-page `.docx` consultation worksheets) verified by `flutter analyze` (`0` issues) and **6 passing widget tests**.

---

## 2. Introduction

Emergency departments, outpatient clinics, and telemedicine intake desks routinely face high patient volume and incomplete clinical histories. Patients rarely present with textbook checklists; instead, they describe one or two initial complaints—such as *"chest pain"* or *"shortness of breath"*—in colloquial language, often omitting relevant accompanying symptoms or failing to recognize dangerous physiological warning signs.

When building an AI-assisted triage tool for this setting, two failure modes commonly appear in naive student or commercial prototypes:

1. **Statistical Overreaction & Lack of Clinical Guardrails:** On balanced synthetic datasets where rare emergencies (`Heart attack`) have the exact same training count (`120` rows) as common benign conditions (`Common Cold`, `GERD`) and far fewer symptoms per row (`3.6` vs. `16.6`), an uncalibrated Naive Bayes model predicts **Myocardial Infarction (Critical Urgency)** from isolated `chest_pain` alone—causing unnecessary panic. Conversely, if a patient reports `chest_pain` plus `sweating` alongside five benign symptoms, a statistical classifier may under-rank cardiac ischemia unless symbolic safety rules step in.
2. **Opaque "Black-Box" Outputs:** A single disease percentage without reasoning—missing supporting hallmarks, unreported hallmarks, alternative differentials, clarifying follow-up questions, vital-sign integration, and logical proof traces—is clinically untrustworthy and unsafe.

**VitalAI** addresses both problems end-to-end:
- **Guided Pre-Triage Intake:** As soon as a patient selects a symptom or speaks via **Hybrid Voice-to-Text** (`Live Voice` or offline `faster-whisper`), VitalAI immediately computes diverse, high-information-gain follow-up questions accompanied by plain-English 1-line symptom descriptions (with zero scary premature disease names).
- **Calibrated Probabilistic Inference + Negative Evidence:** Answering **Yes** adds positive evidence; answering **No** applies true Bayesian negative likelihoods to suppress ruled-out conditions.
- **Deterministic Symbolic Safety & Bedside Context:** An 18-rule Forward-Chaining FOL engine merges ML outputs with **NEWS2 vital signs**, hyperacute chronology, geriatric/diabetic/cardiac/obstetric risk profiles, and allergy/bleeding contraindications to guarantee safe urgency escalation and specialist routing.

---

## 3. Problem Statement

Given:
- A patient's reported binary symptom vector $\mathbf{x} \in \{0, 1\}^{131}$ (entered via chips, search/aliases, free-text clinical notes, or voice dictation),
- An optional confirmed-absent symptom vector $\mathbf{x}_{\text{absent}} \in \{0, 1\}^{131}$ (collected from **"No"** answers to follow-up questions), and
- Optional structured bedside clinical context $\mathcal{B} = (\text{Vitals}, \text{Demographics}, \text{Chronology}, \text{Allergies}, \text{Contraindications})$,

the system must:

1. **Normalize & Extract Inputs Cleanly:** Map clinical synonyms, US/UK spelling variations, typos, colloquial voice transcripts, and negations (`"no fever"`, `"denies cough"`) onto exact validated symptom keys without allowing hallucinated features.
2. **Classify Without Overfitting or Single-Symptom Panic:** Produce well-calibrated posterior probabilities $P(c_k \mid \mathbf{x}, \mathbf{x}_{\text{absent}})$ across **41 diseases** that generalize reliably under incomplete/noisy reporting while respecting realistic clinical base rates.
3. **Actively Narrow Uncertainty Before & After Assessment:** Select non-redundant, cross-disease follow-up questions via Shannon Information Gain so patients can refine ambiguous cases in 2–3 taps without scrolling.
4. **Enforce Deterministic Clinical Safety via First-Order Logic:** Combine statistical predictions, uncertainty metrics, NEWS2 physiological scores, and bedside safety context inside a monotonic forward-chaining FOL engine to determine final **Urgency** (`Low`, `Moderate`, `High`, `Critical`), **Specialist Routing**, **Red Flags**, **Immediate Actions**, **Precautions**, and **Contraindications**, backed by a complete logical proof trace.
5. **Validate Rigorously:** Audit dataset integrity against duplicate leakage, benchmark multiple self-written ML models (`MultinomialNB`, `BernoulliNB`, `CosineKNN`), validate every FOL rule and NEWS2 threshold, and test the entire API and UI automatically.
6. **Deliver High Clinical Usability:** Present results through a responsive, accessible Flutter interface supporting instant consultation export (`.docx` prescription worksheet and printable HTML report) and persistent consultation history.

---

## 4. Literature & Background

VitalAI builds directly upon five foundational pillars of Artificial Intelligence and Medical Informatics:

1. **Bayesian Diagnostic Systems (Naive Bayes in Medicine):** Probabilistic clinical decision support originated with de Dombal's Leeds acute abdominal pain diagnostic system (1972) and the Pathfinder lymph-node pathology system (Heckerman et al., 1992). Despite the conditional independence assumption, Naive Bayes remains widely valued in clinical screening because of its low variance on sparse high-dimensional symptom spaces, closed-form $O(N \cdot F)$ fitting, mathematically calibrated posteriors, and additive log-likelihood interpretability (Mitchell, 1997; Russell & Norvig, 2020).
2. **Rule-Based Medical Expert Systems (MYCIN & Forward Chaining):** Shortliffe's **MYCIN** (1976) pioneered production rules (`IF <premises> THEN <conclusion>`) coupled with explicit reasoning traces (*"why"* and *"how"* explanations) for antimicrobial therapy. Forward-chaining First-Order Logic engines remain the gold standard for clinical safety guardrails because rules fire deterministically, support multi-hop deduction, and can be audited line-by-line by physicians.
3. **Neuro-Symbolic Hybrid Clinical AI:** Contemporary Clinical Decision Support Systems (CDSS) increasingly couple statistical machine learning with symbolic knowledge bases so that probabilistic inference handles noisy symptom overlap while deterministic rules enforce absolute safety floors (Garcez & Lamb, 2023). VitalAI implements this exact paradigm by feeding Naive Bayes posteriors, Shannon entropy, and confidence margins directly as First-Order Logic predicates into the Expert System's working memory.
4. **Physiological Early Warning Scoring (NEWS2):** The Royal College of Physicians' **National Early Warning Score 2 (NEWS2)** standardizes detection of acute physiological deterioration across six core vital signs (`Respiratory Rate`, `SpO2`, `Systolic BP`, `Heart Rate`, `Temperature`, and consciousness/hypertensive crisis flags), triggering tiered escalation at aggregate scores $\ge 5$ (or any single red score of `3`) and emergency response at scores $\ge 7$ (RCP, 2017).
5. **Information-Theoretic Active Questioning:** Selecting clarifying diagnostic questions by maximizing **Shannon Mutual Information** (expected conditional entropy reduction $IG(C; s_j) = H(C) - H(C \mid s_j)$) is a principled Bayesian experimental design technique (Lindley, 1956; Russell & Norvig, 2020) that minimizes the number of questions a sick patient must answer to resolve an ambiguous differential.

---

## 5. Methodology & System Architecture

### 5.1 Dataset Acquisition, Cleaning & Leakage Audit (`backend/ml/data_loader.py`)

VitalAI uses the Kaggle *"Disease Prediction Using Machine Learning"* dataset (`data/Training.csv` and `data/Testing.csv`):
- **Raw Training Set:** `4,920` rows across `41` diseases (`120` rows per disease), `132` raw symptom columns + `1` target column (`prognosis`) + `1` empty trailing column (`Unnamed: 133`).
- **Official Test Set:** `41` rows (`1` row per disease).

Our automated validation pipeline (`load_dataset`) discovered and corrected **three critical data quality defects** that would otherwise corrupt model evaluation:

| # | Defect Discovered in Raw Kaggle CSV | Impact if Unfixed | Automated Resolution in `data_loader.py` |
| :-: | :--- | :--- | :--- |
| 1 | Trailing empty column `Unnamed: 133` caused by stray CSV trailing comma | Corrupts feature count or raises NaN errors during NumPy conversion | `_drop_empty_unnamed_columns()` verifies all values are empty/NaN and drops safely |
| 2 | Duplicate feature `fluid_overload` (all zeros) vs. `fluid_overload.1` (held all `114` positive `Alcoholic hepatitis` rows and `1` test row) | Splits one clinical symptom across two columns and leaves one dead zero-variance feature | Automatically merges pandas `.1` suffix columns via element-wise `np.maximum` (logical OR), consolidating `132` raw columns into **131 clean active binary features** |
| 3 | **Severe Duplicate Leakage:** `4,616 / 4,920` training rows (`93.82%`) are exact duplicates, collapsing to **304 unique `(symptom_vector, disease)` patterns** (`0` label conflicts); furthermore, **all `41 / 41` rows of `Testing.csv` appear verbatim in `Training.csv`** | Standard random K-fold CV on raw rows leaks identical copies across train/validation splits, giving misleading 100% scores | `deduplicate_patterns()` collapses rows to the **304 unique patterns** prior to **Deduplicated Stratified 5-Fold CV**, and `perturb_symptoms()` adds **20% & 40% symptom dropout + random noise** to test true generalization |

### 5.2 Neuro-Symbolic System Architecture

```mermaid
flowchart TD
    subgraph UI["Frontend — Flutter Clinical UI (Dark Mode Default, Zero Purple)"]
        V["Voice Input\nLive Web Speech API / Offline MediaRecorder"]
        T["Free-Text Note / Symptom Chips / Search Aliases"]
        CTX["Bedside Clinical Context\nVitals (NEWS2), Demographics, Chronology, Allergies"]
        GI["Guided Intake Card\nLive Pre-Triage Yes/No Questions + 1-Line Hints"]
        RES["Triage Result Workspace\nUrgency Banner, Differentials, Proof Trace, History, Print & .docx"]
    end

    subgraph API["Backend — FastAPI REST Service (backend/api/app.py)"]
        EP_STT["POST /transcribe"]
        EP_PARSE["POST /parse-symptoms"]
        EP_SUG["POST /suggest-followups"]
        EP_PRED["POST /predict & /export-docx"]
        EP_HIST["GET/POST/DELETE /history"]
    end

    subgraph AI_IN["Intake AI Pipeline"]
        WHISP["faster-whisper base.en CPU INT8\n(Silero VAD + Gemini Audio Fallback)"]
        LLM["Gemini Model Cascade + Whitelist Guardrail\n(Emergency Offline Regex + Fuzzy Fallback)"]
    end

    subgraph AI_CORE["Core Dual-AI Neuro-Symbolic Engine"]
        NB["AI Component 1: Self-Written Multinomial NB\nLaplace alpha=0.1 + Clinical Priors + Negative Evidence"]
        IG["Diverse Shannon Information-Gain Selector"]
        NEWS["NEWS2 Physiological Scorer (6 Vitals)"]
        FOL["AI Component 2: Forward-Chaining FOL Engine\n18 Production Rules (R1-R18) to Fixpoint"]
    end

    V --> EP_STT --> WHISP --> EP_PARSE
    T --> EP_PARSE --> LLM --> UI
    UI -->|"On every symptom tap"| EP_SUG --> NB --> IG --> GI
    UI -->|"Assess Triage"| EP_PRED --> NB
    CTX --> EP_PRED --> NEWS --> FOL
    NB -->|"Top-K Posteriors, Entropy, Margin, Lift"| FOL
    FOL -->|"Urgency, Specialist, Red Flags, Contraindications, Proof Trace"| RES
    RES <--> EP_HIST
```

### 5.3 Input Handling, Alias Resolution & Hybrid Voice/Text Intake

1. **Canonical Synonym & Typo Dictionary (`backend/ml/symptom_aliases.py`):** Maps clinical terminology (`dyspnea` $\rightarrow$ `breathlessness`, `diaphoresis` $\rightarrow$ `sweating`, `dysuria` $\rightarrow$ `burning_micturition`), US/UK spellings (`diarrhea` $\rightarrow$ `diarrhoea`), and Kaggle dataset typos (`cold_hands_and_feets`, `swollen_extremeties`, `scurring`) cleanly onto the 131 canonical features across **6 clinical body-system categories** (`Cardio & Respiratory`, `GI & Hepatic`, `Neurological`, `Skin & Nails`, `Fever & Systemic`, `Urinary, Endocrine & Joints`), verified conflict-free by unit tests.
2. **131 Plain-English Symptom Explanations (`SYMPTOM_DESCRIPTIONS`):** Every single symptom key has a dedicated 1-line lay explanation (e.g., `swelled_lymph_nodes` $\rightarrow$ *"Tender or swollen pea-sized lumps in the neck, armpits, or groin."*, `phlegm` $\rightarrow$ *"Thick mucus coughed up from your chest or throat."*) so patients immediately understand follow-up questions without seeing premature disease labels.
3. **Gemini-Default Semantic Parser + Anti-Hallucination Whitelist (`backend/ml/symptom_parser.py`):** Prioritizes Gemini AI via a fault-tolerant 4-model cascade (`gemini-flash-lite-latest` $\rightarrow$ `gemini-3-flash-preview` $\rightarrow$ `gemini-3.1-flash-lite-preview` $\rightarrow$ `gemini-flash-latest`) at `temperature = 0.0` with JSON mode. Every returned key is verified against the exact 131-feature whitelist (blocking hallucinations into `unmapped_terms`). If offline or unconfigured, it falls back seamlessly to a deterministic offline parser featuring clause splitting, negation filtering (`no`, `not`, `without`, `denies`, `rules out`), longest-first multi-word span matching, and `difflib` fuzzy matching (`cutoff = 0.87`).
4. **Hybrid Voice-to-Text (`frontend/lib/services/voice_dictation_web.dart` + `backend/ml/voice_transcriber.py`):**
   - **Live Voice:** Uses the Browser Web Speech API for real-time interim/final transcription directly in Chrome.
   - **Offline Voice:** Records audio via `MediaRecorder` (`audio/webm`), posts to `POST /transcribe`, and transcribes locally on CPU with **`faster-whisper` (`base.en`, CTranslate2 INT8)** using `beam_size=1`, **Silero VAD (`vad_filter=True`)**, and a clinical vocabulary prompt (`CLINICAL_STT_PROMPT`), with automatic Gemini native audio fallback if Whisper is absent.

### 5.4 FastAPI REST Backend & Error Handling (`backend/api/app.py`, `schemas.py`, `docx_export.py`)

| Endpoint | Method | Purpose & Validation / Error Handling |
| :--- | :---: | :--- |
| `/health` | `GET` | Reports model load state, feature/class counts (`131`/`41`), KB coverage (`41`), LLM translator status, and local STT availability |
| `/symptoms` | `GET` | Lists all 131 symptoms with display names, body-system categories, and aliases; supports `?q=` search matching keys, display names, and clinical synonyms |
| `/parse-symptoms` | `POST` | Extracts canonical symptom keys, negated terms, and unmapped terms from free text / voice transcripts (`HTTP 422` on blank input) |
| `/transcribe` | `POST` | Converts uploaded audio clips into clean punctuated clinical sentences (`HTTP 400` on empty audio, `HTTP 413` over 15 MB, `HTTP 503` if no STT engine available) |
| `/suggest-followups` | `POST` | Fast pre-triage active questioning returning diverse high-IG follow-ups with 1-line symptom descriptions (`HTTP 422` on empty list, `HTTP 400` on unknown keys) |
| `/predict` | `POST` | Full neuro-symbolic triage pipeline accepting symptoms, confirmed-absent symptoms, vitals, demographics, chronology, allergies & contraindications (`HTTP 422`/`400`/`503`) |
| `/export-docx` | `POST` | Generates and streams a single-page OpenXML Word consultation & prescription sheet (`vitalai_consultation_note.docx`) containing VitalAI triage, NEWS2 vitals, contraindications, and blank boxes for handwritten labs/Rx/notes |
| `/history` & `/history/{id}` | `GET`/`POST`/`DELETE` | Persistent local JSON consultation history CRUD (`data/consultation_history.json`, capped at 50 recent records, atomic save/delete) |
| `/metrics` | `GET` | Exposes dataset diagnostics, 3-model comparison metrics, and overfitting audit summary (`?compact=true`) |

### 5.5 User Interface & Usability Design (`frontend/`)

Built in **Flutter** (`frontend/lib/`) following a **low-cognitive-load clinical design**:
- **Dark Mode Default (Zero Purple Palette) + Light Mode Toggle:** Uses calm clinical obsidian/slate surfaces with high-contrast teal (`#14B8A6`), sky cyan (`#38BDF8`), emerald (`#10B981`), amber, and crimson urgency semantics—eliminating visual fatigue and clutter.
- **Zero-Scroll Pre-Triage Guided Intake:** Selecting even one symptom immediately replaces the empty right-hand placeholder with **Quick Follow-Up Questions (`Guided Intake`)**, displaying `Yes` / `No` controls, 1-line symptom explanations, confirmed-absent pills, and an **Assess Triage Now** CTA. After assessment, follow-up questions remain promoted directly above `Top Differential Possibilities` and missing hallmarks are directly tappable.
- **Bedside Clinical Context Panel (`clinical_context_panel.dart`):** Collapsible 4-tab bar for **Vitals & NEWS2** (with live client-side NEWS2 badge calculation), **Demographics** (age, sex, smoking, pregnancy, chronic comorbidities), **Chronology** (onset speed + duration), and **Allergies & Safety** (drug allergies + bleeding/ulcer/anticoagulant contraindications).
- **Clinical Output & Workflow Tools:** Glanceable Urgency Banner, NEWS2 & Contraindication safety callouts, progressive-disclosure collapsed panels for `Other Possible Causes` and `Rule Logic & Symptom Weights`, persistent **History Drawer** (with clean state reset on restore so prior vitals never bleed into restored records), **Copy Note**, browser **Print Report** (`report_printer*.dart`), **Download Word (`.docx`)**, and **Model Audit** modal.

### 5.6 Modular Project Structure

```text
VitalAI/
├── backend/
│   ├── ml/
│   │   ├── data_loader.py         # CSV validation, fluid_overload.1 merge, deduplication, stratified K-fold
│   │   ├── naive_bayes.py         # Self-written Multinomial & Bernoulli NB, clinical priors, negative evidence, IG
│   │   ├── knn_baseline.py        # Self-written L2-normalized Cosine-Similarity Weighted KNN baseline
│   │   ├── evaluate_model.py      # Alpha tuning sweep, deduplicated CV, 20%/40% dropout stress tests, plots
│   │   ├── train_model.py         # CLI model training, calibration & automated overfitting gate
│   │   ├── symptom_aliases.py     # 131 canonical synonyms, 6 body-system categories, 131 1-line descriptions
│   │   ├── symptom_parser.py      # Gemini cascade semantic normalizer + whitelist + offline regex/fuzzy parser
│   │   └── voice_transcriber.py   # Offline faster-whisper (base.en INT8 + Silero VAD) + Gemini audio fallback
│   ├── logic/
│   │   ├── knowledge_base.py      # 41-disease clinical ontology, urgency lattice & CLINICAL_PRIOR_WEIGHTS
│   │   ├── news2.py               # Continuous-threshold NEWS2 physiological scoring engine
│   │   └── expert_system.py       # 18-rule Forward-Chaining FOL inference engine (R1–R18) & proof trace
│   ├── api/
│   │   ├── app.py                 # FastAPI service (9 endpoints, CORS, validation, history CRUD)
│   │   ├── schemas.py             # Pydantic v2 request/response contracts with automatic alias normalization
│   │   ├── docx_export.py         # Pure-Python OpenXML (.docx) consultation & prescription sheet builder
│   │   └── healthcheck.py         # Readiness probe for launcher script
│   └── artifacts/                 # nb_model.npz, nb_model_meta.json, evaluation_report.json, plots
├── frontend/                      # Flutter Web / Windows / Mobile clinical application
│   ├── lib/
│   │   ├── main.dart              # Zero-purple Dark/Light clinical themes
│   │   ├── models/triage_models.dart
│   │   ├── services/              # API client, file saver, print report, Web Speech + MediaRecorder dictation
│   │   ├── widgets/               # Symptom selector, clinical context panel, triage results, history drawer, animations
│   │   └── screens/triage_screen.dart
│   └── test/widget_test.dart      # 6 end-to-end Flutter widget tests
├── tests/                         # 38 Pytest unit, ML, parser, FOL rule & FastAPI integration tests
├── ai algos/                      # Minimal pure-Python textbook implementations for viva walkthrough
│   ├── 01_naive_bayes.py
│   ├── 02_cosine_knn.py
│   └── 03_forward_chaining.py
├── data/                          # Kaggle Training.csv & Testing.csv
├── docs/                          # Lab_Report.md & Viva_Guide.md
└── run_vitalai.bat                # One-click Windows launcher
```

---

## 6. Algorithm Explanation

### 6.1 Justification of AI Technique Selection

| AI Component | Algorithm Chosen | Why It Is Highly Suitable for Clinical Triage |
| :--- | :--- | :--- |
| **Component 1 (ML Classifier)** | **Self-Written Multinomial Naive Bayes** (with Clinical Priors & Negative Evidence) | Sparse 131-feature binary vectors across 41 classes with only `304` unique patterns cause high-variance models (deep trees/neural nets) to overfit. Multinomial NB fits in ~10 ms ($O(N \cdot F)$), outputs smooth calibrated posteriors, handles partial unreported symptoms gracefully without falsely penalizing unasked items, and explains every prediction via additive log-likelihood lift. |
| **Baseline Comparison ML** | **Self-Written Cosine-Similarity Weighted KNN (`k=5`)** | Non-parametric instance-based benchmark whose cosine angle metric is invariant to symptom-vector length, validating that our generative Naive Bayes model matches or exceeds distance-based performance under symptom dropout while offering calibrated posteriors and negative-evidence math. |
| **Component 2 (Symbolic AI)** | **Forward-Chaining First-Order Logic (FOL) Expert System (`R1`–`R18`)** | Clinical red flags (cardiac ischemia, acute stroke, meningeal triad, shock NEWS2 vitals, hyperacute onset, aspirin/bleeding contraindications) require **100% deterministic, zero-hallucination, auditable rules** that can chain across multiple hops and override statistical rankings when patient safety demands escalation. |

### 6.2 AI Component 1 — Calibrated Multinomial Naive Bayes (`backend/ml/naive_bayes.py`)

Implemented entirely from first principles in NumPy (`MultinomialNaiveBayes` and `BernoulliNaiveBayes`):

1. **Epidemiological Clinical Log-Priors:**
   In Kaggle's dataset, every disease has exactly `120` rows (flat $1/41$ prior), and `Heart attack` has only `3.6` symptoms/row vs. `16.6` for `Common Cold`. Because Multinomial NB normalizes by total symptom mass per disease, isolated `chest_pain` previously received an artificial `4.6×` boost toward `Heart attack`. Using outpatient prevalence weights $w_c$ from `CLINICAL_PRIOR_WEIGHTS` (e.g., `Common Cold: 5.0`, `GERD: 3.5`, `Hypertension: 2.2`, `Pneumonia: 1.4`, `Heart attack: 0.45`, `Paralysis (brain hemorrhage): 0.40`, `AIDS: 0.35`):
   $$\log P(c_k) = \log\!\left(\frac{w_k}{\sum_{m=1}^{41} w_m}\right)$$

2. **Laplace-Smoothed Feature Log-Likelihoods ($\alpha = 0.1$):**
   $$\log P(s_j \mid c_k) = \log(N_{k,j} + \alpha) - \log\!\left(\sum_{m=1}^{131} (N_{k,m} + \alpha)\right)$$
   Empirical binary symptom prevalence is simultaneously stored via Jeffreys smoothing for negative-evidence updates and information gain:
   $$\hat{p}_{k,j} = \frac{N_{k,j} + 0.5}{N_k + 1.0}$$

3. **Joint Log-Likelihood with Confirmed-Absent Bayesian Negative Evidence:**
   For active symptoms $\mathbf{x}$ and explicitly denied symptoms $\mathbf{x}_{\text{absent}}$ (disjoint from $\mathbf{x}$):
   $$\tilde{p}_{k,j} = \operatorname{clip}(\hat{p}_{k,j},\; 10^{-6},\; 0.80)$$
   $$\ell_k(\mathbf{x}, \mathbf{x}_{\text{absent}}) = \log P(c_k) + \sum_{j=1}^{131} x_j \log P(s_j \mid c_k) + \sum_{j=1}^{131} x_{\text{absent}, j} \log(1 - \tilde{p}_{k,j})$$
   *Design Insight:* Capping negative-evidence sensitivity at `0.80` limits each denied hallmark to at most a `~5×` likelihood penalty (`log(0.20) = -1.61`), preventing synthetic 95% template prevalence from collapsing a classic MI triad (`chest_pain + breathlessness + sweating`) merely because secondary `vomiting` is absent, while cleanly dropping isolated `chest_pain` Heart Attack probability from `7.1%` to `0.3%` when `sweating` and `breathlessness` are denied.

4. **Numerically Stable Log-Sum-Exp Posterior Normalization:**
   $$M = \max_{m} \ell_m, \qquad P(c_k \mid \mathbf{x}, \mathbf{x}_{\text{absent}}) = \frac{\exp(\ell_k - M)}{\sum_{m=1}^{41} \exp(\ell_m - M)}$$

5. **Uncertainty Quantification & Explainability:**
   - **Normalized Shannon Entropy:** $H_{\text{norm}} = \frac{-\sum_k p_k \log p_k}{\log(41)} \in [0, 1]$.
   - **Confidence Margin:** $\Delta = p_{(1)} - p_{(2)}$.
   - **Per-Symptom Log-Likelihood Lift:** $\text{Lift}(j, c^*) = \log P(s_j \mid c^*) - \frac{1}{40}\sum_{k \neq c^*} \log P(s_j \mid c_k)$.
   - **Supporting & Missing Hallmarks:** Ranked via normalized prominence $R_{k,j} = P(s_j \mid c_k) / \max_m P(s_m \mid c_k)$ (`>= 0.25` for matched supporting symptoms; `>= 0.40` for unreported hallmarks).

### 6.3 Active Questioning Helper — Diverse Shannon Information Gain (`_select_diverse_followups`)

To narrow uncertain differentials in 2–3 taps both **before** (`POST /suggest-followups`) and **after** (`POST /predict`) triage:

1. Compute current posterior entropy in bits: $H(C) = -\sum_c p_c \log_2 p_c$.
2. Identify the plausible candidate set $\mathcal{P}$ (up to top 6 diseases with $p_c \ge 0.015$, minimum 2).
3. For every unasked symptom $s_j$ (neither active nor confirmed absent) with $\max_{c \in \mathcal{P}} \hat{p}_{c,j} \ge 0.15$:
   $$P(s_j = 1) = \sum_{c=1}^{41} p_c \, \hat{p}_{c,j}, \qquad P(s_j = 0) = 1 - P(s_j = 1)$$
   $$P(c \mid s_j = 1) = \frac{p_c \, \hat{p}_{c,j}}{P(s_j = 1)}, \qquad P(c \mid s_j = 0) = \frac{p_c (1 - \hat{p}_{c,j})}{P(s_j = 0)}$$
   $$IG(C; s_j) = \max\!\Big(0,\; H(C) - \big[P(s_j=1)\,H(C \mid s_j=1) + P(s_j=0)\,H(C \mid s_j=0)\big]\Big)$$
4. **3-Pass Greedy Disease Diversification:** Selects top-IG questions across distinct target diseases while rejecting redundant correlated symptoms whose mean L1 prevalence-signature distance across $\mathcal{P}$ is `< 0.15`, ensuring every question explores a genuinely different diagnostic branch.

### 6.4 Baseline ML Classifier — Distance-Weighted Cosine KNN (`backend/ml/knn_baseline.py`)

Implemented from scratch in NumPy (`CosineKNNClassifier`, `k=5`, `deduplicate=True`):
1. Deduplicates exact training patterns and L2-normalizes every prototype vector: $\hat{\mathbf{x}}_i = \mathbf{x}_i / \|\mathbf{x}_i\|_2$.
2. Computes all pairwise cosine similarities via one vectorized matrix multiply: $\mathbf{S} = \hat{\mathbf{X}}_q \hat{\mathbf{X}}_{\text{train}}^\top$.
3. Uses $O(N)$ `np.argpartition` to select the top-$k$ neighbors and computes similarity-weighted class votes $w_m = \max(s_m, 0) + 10^{-9}$, normalized into posterior probabilities.

### 6.5 AI Component 2 — Forward-Chaining FOL Expert System & NEWS2 (`backend/logic/expert_system.py`, `news2.py`)

#### NEWS2 Physiological Scoring Algorithm (`compute_news2`)
Evaluates up to 6 bedside vital signs using continuous Royal College of Physicians Scale 1 boundaries (eliminating decimal gaps between integer thresholds) plus diastolic hypertensive crisis screening:

| Vital Parameter | 3 pts (Red Score) | 2 pts | 1 pt | 0 pts (Normal) |
| :--- | :---: | :---: | :---: | :---: |
| **Respiratory Rate (/min)** | $\le 8$ or $> 24$ | $20 < \text{RR} \le 24$ | $8 < \text{RR} < 12$ | $12 \le \text{RR} \le 20$ |
| **SpO₂ (%) — Scale 1** | $\le 91$ | $91 < \text{SpO}_2 \le 93$ | $93 < \text{SpO}_2 \le 95$ | $> 95$ |
| **Systolic BP (mmHg)** | $\le 90$ or $\ge 220$ | $90 < \text{BP} \le 100$ | $100 < \text{BP} \le 110$ | $110 < \text{BP} < 220$ *(alert $\ge 180$)* |
| **Heart Rate (BPM)** | $\le 40$ or $> 130$ | $110 < \text{HR} \le 130$ | $40 < \text{HR} \le 50$ or $90 < \text{HR} \le 110$ | $50 < \text{HR} \le 90$ |
| **Temperature (°C)** | $\le 35.0$ | $> 39.0$ | $35.0 < T \le 36.0$ or $38.0 < T \le 39.0$ | $36.0 < T \le 38.0$ |
| **Diastolic BP (mmHg)** | *(Crisis if $\ge 120$)* | — | — | Severe alert if $\ge 110$ |

Tier resolution: **`CRITICAL`** (score $\ge 7$ or Diastolic $\ge 120$) $\rightarrow$ **`HIGH`** (score $\ge 5$ or any single `3`-point Red Score) $\rightarrow$ **`MODERATE`** (score `1–4` or BP alert) $\rightarrow$ **`LOW`** (score `0`).

#### Monotonic Forward-Chaining Fixpoint Algorithm (`TriageExpertSystem.evaluate`)
```text
1. Initialize set-backed WorkingMemory with ground FOL facts:
     HasSymptom(s), SymptomCount(n), PredictedDisease(d1, p1), CandidateDisease(dk, pk),
     ConfidenceMargin(m), NormalizedEntropy(H), News2Tier(score, tier), VitalAlert(msg),
     OnsetSpeed(o), PatientAge(a), HasComorbidity(c), IsPregnant(), HasAllergy(al), HasContraindication(ct)
2. For iteration = 1 .. 10:
     changed = False
     For rule in DEFAULT_RULES (R1 .. R18):
         For (matched_facts, conclusions, explanation) in rule.evaluate(WorkingMemory):
             newly_asserted = insert only unseen conclusions into WorkingMemory
             If newly_asserted is non-empty:
                 changed = True
                 append InferenceStep(iteration, rule.name, matched_facts, newly_asserted, explanation)
     If not changed:
         break   # Monotonic fixpoint guaranteed
3. Extract FinalUrgency (max along Low < Moderate < High < Critical), FinalSpecialist,
   RedFlagActive, ImmediateAction, Precaution, Warning, DemographicAlert, ContraindicationAlert,
   and full InferenceStep proof trace.
```

#### Complete 18-Rule Knowledge Base (`DEFAULT_RULES`)

| Rule | Category | Premise (IF) | Asserted Conclusion (THEN) |
| :--- | :--- | :--- | :--- |
| **`R1_DiseaseTaxonomy`** | Taxonomy | `PredictedDisease(d, p)` | `DiseaseCategory`, `BaselineUrgency`, `BaseSpecialist`, `ContagiousDisease` (if communicable) |
| **`R2_CardiacRedFlag`** | Red Flag | `HasSymptom('chest_pain')` $\land$ (`breathlessness` $\lor$ `sweating` $\lor$ `palpitations`) | `RedFlagActive`, `EscalatedUrgency('Critical')`, `OverrideSpecialist('Cardiologist / Emergency Medicine')` |
| **`R3_NeuroStrokeRedFlag`** | Red Flag | (`weakness_of_one_body_side` $\lor$ `slurred_speech`) $\land$ companion neuro deficit | `RedFlagActive`, `EscalatedUrgency('Critical')`, `OverrideSpecialist('Neurologist / Emergency Medicine')` |
| **`R4_CriticalOrganCrisis`** | Red Flag | `HasSymptom(s)` for $s \in \{\text{coma}, \text{acute\_liver\_failure}, \text{stomach\_bleeding}\}$ | `RedFlagActive`, `EscalatedUrgency('Critical')`, `OverrideSpecialist('Emergency Medicine / Critical Care')` |
| **`R5_MeningealRedFlag`** | Red Flag | `high_fever` $\land$ `stiff_neck` $\land$ `headache` | `RedFlagActive('Possible Meningeal Irritation Triad')`, `EscalatedUrgency('Critical')`, ER/ID specialist |
| **`R6_PulmonaryHemoptysis`** | Red Flag | `blood_in_sputum` $\land$ (`high_fever` $\lor$ `breathlessness` $\lor$ `weight_loss`) | `RedFlagActive`, `EscalatedUrgency('High')`, `OverrideSpecialist('Pulmonologist')` |
| **`R7_SevereDehydration`** | Red Flag | `dehydration` $\land$ `sunken_eyes` $\land$ (`vomiting` $\lor$ `diarrhoea`) | `RedFlagActive('Severe Fluid Depletion Risk')`, `EscalatedUrgency('High')` |
| **`R8_LowConfidenceDifferential`** | Uncertainty | `PredictedDisease(_, p)` $\land$ `ConfidenceMargin(m)` where $p < 0.65 \lor m < 0.20$ | `DifferentialAlert('Ambiguous ML Posterior')`, `Warning` |
| **`R9_SparseSymptomGuard`** | Uncertainty | `SymptomCount(n)` where $n \le 1$ | `DifferentialAlert('Sparse Symptom Input')`, `Warning` |
| **`R10_HighUrgencyDifferentialSafety`** | **Multi-Hop** | `DifferentialAlert` $\land$ `CandidateDisease(c, p_c)` ($p_c \ge 0.15$) with $\text{urgency}(c) > \text{urgency}(\text{top})$ | `EscalatedUrgency(base_urgency(c))`, `Precaution` |
| **`R11_InfectionControl`** | Public Health | `ContagiousDisease(d)` $\land$ `PredictedDisease(d, p)` ($p \ge 0.45$) | `Precaution` (respiratory/contact isolation guidance) |
| **`R15_VitalSignsNews2Escalation`** | Bedside Vitals | `News2Tier(score, 'CRITICAL')` or `('HIGH')` | `EscalatedUrgency('Critical'/'High')`, `RedFlagActive('VITAL CRISIS/ABNORMALITY')`, resuscitation `ImmediateAction` + ER override |
| **`R16_ChronologyOnsetEscalation`** | Chronology | `OnsetSpeed('hyperacute_sudden')` $\land$ acute vascular/neuro/cardiopulmonary symptom | `RedFlagActive('CHRONOLOGY ALERT')`, `EscalatedUrgency('Critical'` or `'High')` |
| **`R17_DemographicAndComorbidityRisk`** | Risk Profile | Age $\ge 65$, `diabetes`, `coronary_artery_disease`, `hypertension`, `asthma_copd`, `immunocompromised`, `pregnancy`, or `active` smoking with relevant symptoms | Targeted `DemographicAlert` notes + `EscalatedUrgency('High')` for CAD or immunocompromised febrile cases |
| **`R18_AllergyAndContraindicationAudit`** | **Multi-Hop** | `HasAllergy` (`aspirin_nsaid`, `penicillin`, `contrast_dye`) or `HasContraindication` (`active_bleeding`, `anticoagulant_use`, `peptic_ulcer`) combined with `DiseaseCategory` / `RedFlagActive` | Context-aware `ContraindicationAlert` (e.g., **cardiac aspirin protocol substitution**, `High` escalation on active bleeding) |
| **`R12_ResolveFinalUrgency`** | **Multi-Hop** | All `BaselineUrgency` + `EscalatedUrgency` facts | `FinalUrgency(max_rank)` along `Low < Moderate < High < Critical` |
| **`R13_ResolveFinalSpecialist`** | **Multi-Hop** | `OverrideSpecialist` (priority) or `BaseSpecialist` | `FinalSpecialist` |
| **`R14_CriticalEmergencyAction`** | **Multi-Hop** | `FinalUrgency('Critical')` | Mandatory ER dispatch `ImmediateAction` |

### 6.6 Meaningful Integration of the Two AI Components

Unlike loosely coupled student projects that run two algorithms independently, VitalAI's ML and FOL engines are **deeply interdependent**:
1. **ML $\rightarrow$ FOL Predicate Grounding:** Naive Bayes probabilities (`PredictedDisease`, `CandidateDisease`), `ConfidenceMargin`, and `NormalizedEntropy` are asserted directly as First-Order Logic facts into `WorkingMemory`.
2. **Multi-Hop Uncertainty Escalation (`Naive Bayes` $\rightarrow$ `R8`/`R9` $\rightarrow$ `R10` $\rightarrow$ `R12`):** When Naive Bayes is uncertain (`p1 < 0.65` or `margin < 0.20`), `R8` asserts `DifferentialAlert`, causing `R10` to inspect Naive Bayes's runner-up probability distribution and safely escalate urgency if any candidate with $p \ge 0.15$ carries higher clinical risk.
3. **Safety Overrides Over ML (`R2`–`R5`, `R15`, `R16`):** Even if Naive Bayes assigns its highest probability to a benign disease (e.g., `GERD`), cardiac/stroke red flags or a `CRITICAL` NEWS2 score deterministically override `FinalUrgency` to `Critical` and route the patient to Emergency Medicine.
4. **Context-Aware Contraindication Chaining (`R1`/`R2` $\rightarrow$ `R18`):** Rule `R18` checks whether `R1` derived `DiseaseCategory(_, 'cardiovascular')` OR `R2` fired a cardiac red flag—switching an `aspirin_nsaid` allergy alert from generic analgesic avoidance to a **mandatory acute cardiac antiplatelet substitution protocol**.

---

## 7. Results, Diagnostic Plots & System Demonstration

All results below were verified directly against the live trained FastAPI service (`backend/api/app.py` + `backend/artifacts/nb_model.npz`).

### 7.1 Calibration Study: Solving Single-Symptom `Chest Pain` Overreaction

| Patient Input Scenario | Top Differential Posteriors (Calibrated Model) | Urgency & Specialist | Clinical Behavior Verified |
| :--- | :--- | :--- | :--- |
| **A. Isolated `chest_pain`** | **GERD (36.7%)**, Hypertension (26.3%), Common Cold (18.7%), Pneumonia (8.2%), Heart Attack (7.1%) | **Moderate** (`Gastroenterologist`), `DifferentialAlert = True` | No false `Critical` Heart Attack panic; `R8` + `R9` + `R10` fire safely |
| **B. `chest_pain` + `No sweating`, `No breathlessness`** | **GERD (44.3%)**, Hypertension (31.7%), Common Cold (22.6%), Pneumonia (0.4%), Heart Attack (**0.3%**) | **Moderate** (`Gastroenterologist`) | Bayesian negative evidence reduces Heart Attack 23× (`7.1%` $\rightarrow$ `0.3%`) |
| **C. `chest_pain` + `runny_nose`** | **Common Cold (98.9%)**, GERD (0.5%), Hypertension (0.4%) | **Low** (`General Physician`) | Cleanly resolves benign cold-associated chest discomfort |
| **D. `chest_pain` + `breathlessness` + `sweating`** | **Myocardial Infarction (84.7%)**, Pneumonia (13.4%), Tuberculosis (2.0%) | **Critical** (`Cardiologist / Emergency Medicine`) | Classic MI triad immediately triggers `R2_CardiacRedFlag` + ER dispatch |

### 7.2 Live Pre-Triage Guided Intake (`POST /suggest-followups` for `["chest_pain"]`)

Before the user ever taps `Assess Triage`, VitalAI immediately surfaces 4 diverse, high-information-gain questions paired with plain-English 1-line symptom descriptions (and zero premature disease labels):

| Live Question Presented | Plain-English 1-Line Explanation Shown to Patient | Info Gain (bits) |
| :--- | :--- | :---: |
| **Do you also have phlegm?** | *Thick mucus coughed up from your chest or throat.* | `0.8113` |
| **Do you also have stomach pain?** | *Aching, cramping, or burning pain in the upper or middle stomach area.* | `0.7988` |
| **Do you also have vomiting?** | *Forcefully throwing up stomach contents.* | `0.7428` |
| **Do you also have loss of balance?** | *Difficulty staying steady on your feet or veering to one side while walking.* | `0.7064` |

### 7.3 End-to-End Bedside Emergency Trace (`POST /predict`)

**Input:** `symptoms = ["chest_pain", "breathlessness", "sweating"]`, `vitals = {hr: 128, bp_sys: 86, spo2: 91, temp: 37.1, rr: 26}`, `demographics = {age: 67, sex: "male", smoking: "active", comorbidities: ["diabetes", "coronary_artery_disease"]}`, `chronology = {onset: "hyperacute_sudden", duration: "30 minutes"}`, `allergies = ["aspirin_nsaid"]`, `contraindications = ["active_bleeding"]`.

- **ML Output:** `Myocardial Infarction (Heart Attack)` (`84.7%`), `Pneumonia` (`13.4%`), `Tuberculosis (TB)` (`2.0%`) | `normalized_entropy = 0.1312`, `confidence_margin = 0.7131`.
- **NEWS2 Output:** **Score `11` (`CRITICAL`)** — `Severe Tachypnea (26 /min)`, `Critical Hypoxia (SpO2 91%)`, `Hypotensive Shock (Systolic 86 mmHg)`, `Tachycardia (128 BPM)`.
- **Triage Decision:** **Urgency = `Critical`** | **Specialist = `Cardiologist / Emergency Medicine`** | `6` Red Flags | `3` Demographic Alerts (Geriatric/Diabetic atypical ischemia, Known CAD, Active Smoking) | `2` Contraindications (Cardiac Aspirin substitution + Active Bleeding antithrombotic hold).
- **Auditable FOL Proof Trace (12 rule firings reaching fixpoint in 1 iteration):**
  `R1_DiseaseTaxonomy` $\rightarrow$ `R2_CardiacRedFlag` $\rightarrow$ `R15_VitalSignsNews2Escalation` $\rightarrow$ `R16_ChronologyOnsetEscalation` $\rightarrow$ `R17_DemographicAndComorbidityRisk` (×3) $\rightarrow$ `R18_AllergyAndContraindicationAudit` (×2) $\rightarrow$ `R12_ResolveFinalUrgency` $\rightarrow$ `R13_ResolveFinalSpecialist` $\rightarrow$ `R14_CriticalEmergencyAction`.

### 7.4 Ambiguous Differential Escalation (`POST /predict`)

**Input:** `symptoms = ["yellowish_skin", "dark_urine", "abdominal_pain"]`
- **ML Output:** `Jaundice (Hyperbilirubinemia)` (`53.2%`), `Hepatitis D` (`15.7%`), `Hepatitis A` (`14.9%`) | `normalized_entropy = 0.3558`, `low_confidence = True`.
- **FOL Rules Fired:** `R1_DiseaseTaxonomy` $\rightarrow$ `R8_LowConfidenceDifferential` (`DifferentialAlert = True`) $\rightarrow$ `R12_ResolveFinalUrgency` (`High`) $\rightarrow$ `R13_ResolveFinalSpecialist`.

### 7.5 Diagnostic Evaluation Plots

#### Regularization & Overfitting Sweep (`alpha_tuning_curve.png`)
![MultinomialNB Alpha Tuning Curve](../backend/artifacts/alpha_tuning_curve.png)
*Shows Train Error vs. Deduplicated 5-Fold CV Error (left) and Cross-Entropy Log-Loss calibration (right) across $\alpha \in [0.05, 5.0]$, confirming zero overfitting at $\alpha \in \{0.05, 0.1\}$ and clear underfitting as $\alpha \ge 0.5$.*

#### 41-Class Confusion Matrix (`confusion_matrix.png`)
![41-Class Confusion Matrix](../backend/artifacts/confusion_matrix.png)
*Clean diagonal across all 41 disease classes with zero off-diagonal misclassifications on the held-out evaluation benchmark.*

#### Multi-Model & Symptom-Dropout Robustness Comparison (`model_comparison.png`)
![Model Comparison and Dropout Robustness](../backend/artifacts/model_comparison.png)
*Side-by-side comparison of `MultinomialNB`, `BernoulliNB`, and `CosineKNN (k=5)` across Official Test, Deduplicated 5-Fold CV, 20% Dropout + Noise, and 40% Dropout + Noise stress tests.*

#### 60-Case Custom Unseen Clinical Stress-Test (`custom_benchmark_comparison.png`)
![60-Case Custom Unseen Clinical Benchmark](../backend/artifacts/custom_benchmark_comparison.png)
*Evaluation on 60 independently authored realistic clinical vignettes (43/50 strictly zero-overlap with `Training.csv`), demonstrating why `MultinomialNB` (`96.0%` Top-1 / `100.0%` Top-3) dramatically outperforms `BernoulliNB` (`68.0%` Top-1) on partial 2–4 symptom intake, alongside `100%` pass rates on Bayesian negative evidence (`5/5`) and FOL+NEWS2 safety overrides (`5/5`).*

### 7.6 Clinical Interface & Export Capabilities

- **Flutter Clinical Workspace (`frontend/`):** Defaults to high-contrast Dark Mode (strictly zero purple), featuring instant category filtering, alias search (`dyspnea` $\rightarrow$ `Breathlessness`), Voice Input (`Live Voice` + `Offline Voice`), bulk clinical note extraction, collapsible Bedside Clinical Context tabs with live NEWS2 scoring, instant pre-triage Guided Intake follow-up cards, persistent History Drawer, **Print Report**, and **Download Word (`.docx`)** generating a clinician-ready consultation & prescription sheet.

---

## 8. Testing and Evaluation

### 8.1 Full Machine Learning Model Comparison (`backend/artifacts/evaluation_report.json`)

| Evaluation Metric | `MultinomialNB` ($\alpha=0.05$ / prod $\alpha=0.1$) | `BernoulliNB` ($\alpha=0.25$) | `CosineKNN` ($k=5$) |
| :--- | :---: | :---: | :---: |
| **Training Accuracy** (`4,920` rows) | `100.00%` | `100.00%` | `99.88%` |
| **Training Error Rate** | `0.0000` | `0.0000` | `0.0012` |
| **Official Test Accuracy** (`41` rows) | **`100.00%`** | `100.00%` | `100.00%` |
| **Official Test Macro Precision / Recall / F1** | **`1.0000` / `1.0000` / `1.0000`** | `1.0000` / `1.0000` / `1.0000` | `1.0000` / `1.0000` / `1.0000` |
| **Official Test Top-3 Accuracy** | **`100.00%`** | `100.00%` | `100.00%` |
| **Official Test Log-Loss** | `0.0010` | `0.0000` | `0.0000` |
| **Deduplicated 5-Fold CV Accuracy** (`304` unique) | **`100.00%`** (`std=0.0`) | `100.00%` (`std=0.0`) | `100.00%` (`std=0.0`) |
| **CV Generalization Gap** (`train - val`) | **`0.0000`** | `0.0000` | `-0.0025` |
| **Out-of-Fold Noisy CV** (`20%` drop + `2%` noise) | **`97.08%`** *(Highest)* | `96.76%` | `96.39%` |
| **Perturbed Test** (`20%` drop + `1%` noise, 5 seeds) | `98.05%` | `98.54%` | `98.54%` |
| **Heavy Perturbed Test** (`40%` drop + `1%` noise, 5 seeds) | **`93.66%`** *(Tied Highest)* | `91.22%` | `93.66%` |
| **Training Time** | `10.33 ms` | `10.86 ms` | `9.41 ms` |
| **Overfitting Audit Gate** | **`PASS_LOW_MISTAKE_NO_OVERFIT`** | `PASS_LOW_MISTAKE_NO_OVERFIT` | `PASS_LOW_MISTAKE_NO_OVERFIT` |

**Why `MultinomialNB (alpha=0.1)` was selected over `BernoulliNB` and `CosineKNN` for production:**
1. Achieves the **highest out-of-fold noisy CV accuracy (`97.08%`)** and highest **40% symptom-dropout resilience (`93.66%`)**—critical when sick patients omit many symptoms.
2. Unlike `BernoulliNB` (which automatically penalizes every unentered symptom as absent), `MultinomialNB` cleanly separates *"not yet asked"* from *"explicitly confirmed absent (`No`)"*, enabling exact Bayesian negative evidence updates and epidemiological clinical priors.
3. Unlike `CosineKNN` (which lacks probabilistic symptom-level likelihoods), `MultinomialNB` natively supports Shannon entropy, per-symptom log-likelihood lift, and Shannon Information Gain active questioning.

### 8.2 Laplace Smoothing $\alpha$ Sweep (`MultinomialNaiveBayes` on 304 Deduplicated Patterns)

| $\alpha$ | Mean Train Acc | Deduplicated CV Acc | CV Error Rate | Noisy CV Acc (`20%` drop + `2%` noise) | CV Log-Loss | Gen. Gap | Interpretation |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `0.05` | `100.00%` | `100.00%` | `0.00%` | `97.08%` | `0.0078` | `0.0000` | Clean & accurate |
| **`0.10`** *(Prod)* | **`100.00%`** | **`100.00%`** | **`0.00%`** | **`97.08%`** | **`0.0121`** | **`0.0000`** | **Optimal bias-variance balance** |
| `0.25` | `99.51%` | `99.37%` | `0.63%` | `97.09%` | `0.0307` | `0.0014` | Slight over-smoothing begins |
| `0.50` | `98.19%` | `97.69%` | `2.31%` | `95.10%` | `0.0743` | `0.0050` | Noticeable underfitting |
| `1.00` | `97.70%` | `97.69%` | `2.31%` | `90.45%` | `0.1868` | `0.0001` | Heavy noise degradation |
| `2.00` | `94.98%` | `94.74%` | `5.26%` | `87.77%` | `0.4310` | `0.0023` | High error rate |
| `5.00` | `90.45%` | `88.83%` | `11.17%` | `81.24%` | `1.0005` | `0.0162` | Severe underfitting |

### 8.3 Custom 60-Case Unseen Clinical Stress-Test Benchmark

Because all `41` rows of Kaggle's `Testing.csv` match `Training.csv` verbatim, we additionally evaluated all models on **60 independently authored clinical vignettes** covering realistic partial presentations (`2–4` symptoms, `25` cases), noisy distractors (`15` cases), hard overlapping diseases (`10` cases), confirmed-absent negative evidence (`5` cases), and hidden emergency FOL/NEWS2 safety overrides (`5` cases). Of the 50 ML vignettes, **43 / 50 had zero exact overlap with `Training.csv`**.

| Model | All 50 Cases (Top-1) | All 50 Cases (Top-3) | Zero-Overlap 43 Cases (Top-1 / Top-3) | Partial 2–4 Syms (25) | Noisy + Distractors (15) | Hard Overlaps (10) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **`MultinomialNB` (Prod Calibrated, $\alpha=0.1$)** | **`96.0%`** (`48/50`) | **`100.0%`** (`50/50`) | **`95.3%`** (`41/43`) / **`100.0%`** (`43/43`) | **`100.0%`** | `86.7%` | **`100.0%`** |
| `CosineKNN` ($k=5$, deduplicated) | `96.0%` (`48/50`) | `96.0%` (`48/50`) | `95.3%` (`41/43`) / `95.3%` (`41/43`) | `100.0%` | **`93.3%`** | `90.0%` |
| `BernoulliNB` ($\alpha=0.25$) | `68.0%` (`34/50`) | `80.0%` (`40/50`) | `62.8%` (`27/43`) / `76.7%` (`33/43`) | `64.0%` | `73.3%` | `70.0%` |

- **Key Practical Proof:** On partial real-world intake (`2–4` symptoms), `BernoulliNB` dropped to **`62.8%`** because it implicitly penalizes all ~127 unentered symptoms as absent, whereas calibrated **`MultinomialNB`** achieved **`95.3%` Top-1 / `100.0%` Top-3** on zero-overlap unseen cases, **`5 / 5` (`100%`)** on confirmed-absent negative-evidence tests, and **`5 / 5` (`100%`)** on FOL + NEWS2 clinical safety overrides (including catching hidden `chest_pain + sweating` and NEWS2 shock vitals even when ML predicted `Common Cold > 99%`).

### 8.4 Symbolic FOL Rule & NEWS2 Validation Matrix

Every production rule and clinical boundary condition is verified by automated tests in `tests/test_expert_system.py` and `tests/test_api.py`:

| Validation Target | Verification Test Case | Verified Result |
| :--- | :--- | :--- |
| **41-Disease KB Coverage** | Cross-check all 41 trained ML classes against `DISEASE_KB` & `CLINICAL_PRIOR_WEIGHTS` | 41/41 exact coverage (`0` missing) |
| **Red-Flag Overrides (`R2`–`R7`)** | Benign ML top-1 (`Common Cold` / `GERD`) with `chest_pain + sweating`, stroke focal deficits, or meningeal triad | Deterministically overridden to `Critical` + appropriate ER specialist |
| **Multi-Hop Uncertainty (`R8`/`R9` $\rightarrow$ `R10` $\rightarrow$ `R12`)** | Ambiguous top-1 (`Low`/`Moderate`) with plausible higher-urgency runner-up (`p >= 0.15`) | `DifferentialAlert` fires; escalates cleanly to runner-up's exact `base_urgency` |
| **Infection Control (`R11`)** | Communicable condition with `p >= 0.45` | Asserts respiratory/contact precaution |
| **NEWS2 Continuous Thresholds (`R15`)** | Boundary tests (`temp = 35.05`, `rr = 8`, `spo2 = 91`, `bp_sys = 85`, `bp_dia = 122`, aggregate `>= 7`) | Zero decimal gaps; `CRITICAL`/`HIGH` escalation & resuscitation action asserted |
| **Bedside Context (`R16`–`R18`)** | Hyperacute onset + chest pain; geriatric/diabetic/CAD/pregnancy/immunocompromised; Aspirin allergy in cardiac vs. non-cardiac context; active bleeding | Exact alerts, cardiac aspirin substitution precision, and bleeding urgency escalation |

### 8.5 Automated Software Test Suite Results

| Test Suite | Command | Result | Coverage Summary |
| :--- | :--- | :---: | :--- |
| **Backend Pytest Suite** | `python -m pytest -v` | **38 / 38 Passed** | `test_data_loader.py` (7), `test_naive_bayes.py` (5), `test_expert_system.py` (8), `test_symptom_parser.py` (5), `test_api.py` (13) — covers schema merge, CV, priors, negative evidence, all 18 FOL rules, NEWS2, 131 symptom descriptions, Gemini cascade + whitelist, `/suggest-followups`, `/transcribe`, `/export-docx`, `/history` CRUD, and error status codes (`400`/`422`/`503`) |
| **Flutter Static Analysis** | `flutter analyze` | **0 Issues** | Zero errors, warnings, or lint issues across all Dart modules |
| **Flutter Widget Suite** | `flutter test` | **6 / 6 Passed** | Full triage workflow, alias search + Undo Clear + `.docx` export + Model Audit, zero-purple Dark/Light theme + bulk parser, NEWS2/safety/Confirmed-Absent/Print/History zero-bleed restore, live pre-triage Guided Intake follow-ups, and offline retry banner |
| **Viva Textbook Scripts** | `python "ai algos/*.py"` | **3 / 3 Passed** | Standalone pure-Python textbook demos of Naive Bayes, Cosine KNN, and Forward Chaining |

---

## 9. Ethical Considerations & Professional Practice

1. **Non-Replacement & Clinical Accountability:** AI triage must support—never replace—human clinicians. VitalAI displays an explicit non-diagnostic disclaimer across the UI, API responses, printable HTML reports, and exported `.docx` consultation worksheets.
2. **Algorithmic & Dataset Bias Mitigation:** The Kaggle training CSV contains synthetic textbook templates without patient age, biological sex, ethnicity, or comorbidity variation. Real patients frequently present atypically (e.g., silent myocardial infarction in older adults or diabetic patients). VitalAI partially mitigates this dataset bias via FOL rule **`R17_DemographicAndComorbidityRisk`**, which explicitly injects geriatric, diabetic, CAD, hypertension, COPD, immunocompromised, and obstetric safety cautions regardless of the underlying ML distribution, and via **epidemiological clinical priors** that prevent fear-inducing single-symptom cardiac false alarms.
3. **Safety-First Asymmetric Cost Handling:** In medical triage, a false negative on an acute emergency (missing MI, stroke, meningitis, or septic shock) is far more dangerous than a false positive. Accordingly, VitalAI's FOL Expert System enforces strict asymmetric escalation: red flags, hyperacute onset, and NEWS2 physiological derangement always escalate monotonically (`Low < Moderate < High < Critical`) and can never be downgraded by ML smoothing.
4. **Patient Data Privacy & Local-First Architecture:** Symptom inference is stateless in memory, consultation history is stored exclusively in a local gitignored JSON file (`data/consultation_history.json`) rather than a remote database, offline voice transcription (`faster-whisper`) runs 100% locally on CPU, and optional cloud LLM translation (`Gemini`) sends only anonymized symptom text without requiring patient names or identifiers. API secrets reside strictly in `.env` (excluded via `.gitignore`).
5. **Preventing AI Misuse & LLM Hallucinations:** To prevent generative AI from fabricating medical symptoms or diagnoses, the LLM is strictly limited to **input normalization** (never diagnosis) and gated behind an exact 131-key whitelist (`parse_symptoms_smart`) that drops any unverified term.

---

## 10. Limitations

1. **Binary Symptom Encoding (`0/1`):** The Naive Bayes feature space encodes only symptom presence or confirmed absence, without numeric symptom severity (e.g., pain scale `1–10`) or anatomical radiation modifiers—though bedside vitals and chronology are incorporated via NEWS2 and FOL rules `R15`–`R16`.
2. **Naive Bayes Conditional Independence Assumption:** Multinomial Naive Bayes treats symptoms as conditionally independent given a disease, ignoring multi-symptom co-occurrence correlations outside the specific clusters explicitly encoded in FOL red-flag rules (`R2`–`R7`).
3. **Closed 41-Disease Taxonomy:** Conditions outside the 41 training classes cannot be predicted directly. VitalAI mitigates overconfident misclassification through Shannon entropy / margin alerts (`R8`), sparse-input warnings (`R9`), and `unmapped_terms` reporting during text/voice parsing.
4. **Synthetic Training Corpus:** Because Kaggle's training data derives from 304 repeated textbook symptom templates rather than real prospective hospital EHR cohorts, real-world clinical deployment would require retraining and external validation on IRB-approved, clinician-labeled multi-center patient records.
5. **Voice Recognition Environment Constraints:** Live Web Speech API dictation depends on Chromium/Edge browser support and internet access, while offline `faster-whisper` (`base.en` INT8) trades ~1–3 seconds of local CPU processing time for complete privacy and offline reliability.
6. **Local Storage Security:** Persistent history currently uses a local JSON file suited for an academic desktop/local prototype; production clinical deployment would require encrypted storage, role-based authentication, and HIPAA/GDPR compliance.

---

## 11. Challenges Faced, Team Contributions & Rubric Alignment

### 11.1 Key Engineering & AI Challenges Resolved

1. **Uncovering Silent Dataset Leakage & Broken Schema:** Raw accuracy appeared trivially perfect until auditing revealed 93.82% duplicate rows (`4,616/4,920`) and the all-zero `fluid_overload` vs. `fluid_overload.1` column bug; solving both required building custom deduplication, column merging, and noisy symptom-dropout evaluation from scratch.
2. **Eliminating Single-Symptom Heart Attack Panic Without Breaking Accuracy:** Flat `1/41` Kaggle priors and short 3.6-symptom MI templates caused isolated `chest_pain` to predict Heart Attack (`Critical`). We tested a prevalence-only classifier first (rejected after test accuracy fell to `95.12%`), then engineered **Epidemiological Clinical Priors** + **sensitivity-capped (`0.80`) Bayesian Negative Evidence** + **Diverse Shannon Information Gain**—preserving **100.0% CV/test accuracy** while fixing isolated `chest_pain` completely.
3. **Preventing Premature Patient Anxiety in Pre-Triage UX:** Showing `"Helps distinguish Heart Attack vs. Tuberculosis"` during guided intake alarmed users and left medical jargon unexplained. Adding **131 plain-English 1-line symptom descriptions** and a dedicated pre-triage `/suggest-followups` endpoint made intake calm, self-explanatory, and zero-scroll.
4. **Reliable Cloud-to-Offline AI Resilience:** Handling deprecated Gemini endpoints (`HTTP 404` on `gemini-2.5-flash`) and `AQ.`/`AIza` key formats required building an automatic 4-model cascade plus seamless offline fallback (`faster-whisper` CPU INT8 + deterministic regex/fuzzy NLP).

### 11.2 Group Task Division (4 Members)

- **Member 1 (AI / ML Lead — Abdul Hadi):** Dataset schema & leakage audit (`data_loader.py`), self-written NumPy `MultinomialNaiveBayes`, `BernoulliNaiveBayes`, and `CosineKNNClassifier`, epidemiological prior calibration, Bayesian negative evidence, diverse Shannon Information Gain selector, anti-overfitting CV & dropout stress testing, evaluation plots, and textbook viva scripts (`ai algos/`).
- **Member 2 (Symbolic Logic & Clinical Safety Engineer):** 41-disease clinical knowledge base (`knowledge_base.py`), continuous-threshold NEWS2 scoring engine (`news2.py`), 18-rule Forward-Chaining FOL Expert System (`expert_system.py`), and rule-validation pytest suite.
- **Member 3 (Backend, NLP & Speech Integration):** FastAPI REST service (`app.py`, `schemas.py`), 131-symptom alias & 1-line description dictionary, Gemini cascade semantic parser with whitelist guardrail & offline fallback (`symptom_parser.py`), `faster-whisper` offline voice transcription (`voice_transcriber.py`), persistent history CRUD, and pure-Python OpenXML `.docx` exporter (`docx_export.py`).
- **Member 4 (Frontend UI, Usability & Documentation):** Low-cognitive-load Flutter clinical interface (zero-purple Dark/Light themes, Bedside Clinical Context panel, live Guided Intake follow-up cards, History Drawer, Print Report, Web Speech + MediaRecorder dictation), Flutter widget tests, ethical/limitations analysis, and Lab Report compilation.

### 11.3 AI Lab Project Rubric Alignment Matrix (40 Marks)

| Rubric Criterion | Marks | How VitalAI Achieves "Excellent" |
| :--- | :---: | :--- |
| **Problem Selection & Proposal** | 4 | Real-world clinical triage & patient-safety problem with clear justification (Sections 2–3) |
| **AI Relevance** | 4 | Strong, justified match of Bayesian ML + Forward-Chaining FOL + Shannon IG to medical triage (Section 6.1) |
| **Algorithm Implementation** | 6 | Self-written NumPy Naive Bayes, Cosine KNN, Shannon IG, NEWS2 & 18-rule FOL engine + runnable textbook viva versions in `ai algos/` (Section 6) |
| **Integration of Two AI Components** | 4 | Bidirectional neuro-symbolic integration: ML posteriors/entropy/margin ground FOL facts; multi-hop FOL rules (`R2`–`R18`) enforce overrides & safety (Section 6.6) |
| **Dataset / Input Handling** | 3 | Schema validation, `fluid_overload.1` merge, duplicate-leakage audit, 131-key alias/negation/fuzzy/LLM parser & hybrid voice STT (Sections 5.1, 5.3) |
| **Testing and Evaluation** | 4 | Full metrics (`Acc`, `P/R/F1`, `Log-Loss`, `Top-3`, `CM`), deduplicated CV, 20%/40% dropout tests, 3 diagnostic plots, 38 pytest + 6 Flutter tests (Section 8) |
| **Code Quality** | 3 | Modular `backend/{ml,logic,api}` & `frontend/lib/{models,services,widgets,screens}` architecture, strict typing, docstrings & 0 analyzer issues (Section 5.6) |
| **User Interface / Usability** | 2 | Zero-purple Dark/Light Flutter UI, zero-scroll live Guided Intake, 1-line symptom hints, voice input, Print & `.docx` export, persistent History (Section 5.5) |
| **Report Quality** | 5 | Complete 13-section technical report covering all 12 mandatory headings, formulas, diagrams, plots & verified results |
| **Ethics & Professional Practice** | 2 | Thorough coverage of clinical disclaimer, bias mitigation (`R17`), asymmetric safety, local-first privacy & anti-hallucination guardrails (Section 9) |
| **Presentation & Viva** | 3 | Clear live demo scenarios, recorded challenges, individual contributions, `docs/Viva_Guide.md` & minimal textbook scripts in `ai algos/` (Sections 7, 11) |
| **Total** | **40** | **All rubric requirements fulfilled and verified** |

---

## 12. Conclusion

**VitalAI** delivers a complete, rigorously verified **Neuro-Symbolic Clinical Triage System** that unites **self-written probabilistic Machine Learning** (`MultinomialNaiveBayes` with Laplace smoothing, epidemiological clinical priors, confirmed-absent negative evidence, and diverse Shannon Information-Gain active questioning, benchmarked against `BernoulliNaiveBayes` and `CosineKNN`) with **symbolic Logic-Based Reasoning** (an 18-rule monotonic **Forward-Chaining First-Order Logic Expert System** integrated with continuous **NEWS2** physiological scoring).

By auditing and resolving real data defects (`fluid_overload.1` and 93.82% duplicate leakage), validating generalization through deduplicated 5-fold CV (**100.0%**) and noisy symptom-dropout stress testing (**97.08%–98.05%**), eliminating single-symptom cardiac panic without losing sensitivity to true emergencies, and exposing transparent reasoning alongside hybrid voice intake, plain-English follow-up questions, printable reports, and `.docx` consultation worksheets inside a clean Flutter UI, VitalAI meets and exceeds every technical, analytical, usability, and ethical criterion of the AI Lab Project specification.

---

## 13. References

1. Kaggle Dataset: *Disease Prediction Using Machine Learning* (`kaushil268`), `Training.csv` (`4,920` rows) and `Testing.csv` (`41` rows), `132` raw symptom features across `41` disease classes.
2. Russell, S., & Norvig, P. (2020). *Artificial Intelligence: A Modern Approach* (4th ed.). Pearson. (Chapters on Logical Agents, First-Order Forward Chaining, Probabilistic Reasoning, and Information Theory).
3. Mitchell, T. M. (1997). *Machine Learning*. McGraw-Hill. (Bayesian Learning, Naive Bayes Classifiers, and Laplace Smoothing).
4. Shortliffe, E. H. (1976). *Computer-Based Medical Consultations: MYCIN*. Elsevier. (Rule-based clinical expert systems and auditable inference traces).
5. de Dombal, F. T., Leaper, D. J., Staniland, J. R., McCann, A. P., & Horrocks, J. C. (1972). *Computer-aided diagnosis of acute abdominal pain*. British Medical Journal, 2(5804), 9–13.
6. Heckerman, D. E., Horvitz, E. J., & Nathwani, B. N. (1992). *Toward normative expert systems: Part I. The Pathfinder project*. Methods of Information in Medicine, 31(2), 90–105.
7. Royal College of Physicians (2017). *National Early Warning Score (NEWS) 2: Standardising the assessment of acute-illness severity in the NHS*. London: RCP.
8. Lindley, D. V. (1956). *On a measure of the information provided by an experiment*. The Annals of Mathematical Statistics, 27(4), 986–1005.
9. Garcez, A. d'Avila, & Lamb, L. C. (2023). *Neurosymbolic AI: The 3rd wave*. Artificial Intelligence Review, 56, 12387–12406.
10. Radford, A., Kim, J. W., Xu, T., Brockman, G., McLeavey, C., & Sutskever, I. (2023). *Robust Speech Recognition via Large-Scale Weak Supervision (Whisper)* / SYSTRAN `faster-whisper` (CTranslate2 INT8).
11. FastAPI (`https://fastapi.tiangolo.com/`), NumPy (`https://numpy.org/`), and Flutter (`https://docs.flutter.dev/`) Official Documentation.
