"""National Early Warning Score 2 (NEWS2) physiological scoring engine."""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any


@dataclass(frozen=True)
class News2Assessment:
    """Structured NEWS2 physiological triage score and vital alerts."""

    score: int
    risk_level: str
    tier: str  # "LOW" | "MODERATE" | "HIGH" | "CRITICAL"
    alerts: list[str] = field(default_factory=list)
    has_vitals: bool = False
    has_red_score: bool = False
    has_diastolic_crisis: bool = False
    parameter_scores: dict[str, int] = field(default_factory=dict)


def _to_float(value: Any) -> float | None:
    if value is None or value == "":
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def compute_news2(vitals: dict[str, Any] | None) -> News2Assessment:
    """Compute clinically continuous NEWS2 score (no decimal gaps) and vital alerts.

    Implements Royal College of Physicians NEWS2 Scale 1 thresholds plus diastolic
    hypertensive crisis screening:
      - Aggregate >= 7  -> CRITICAL (High Clinical Risk — Emergency Response)
      - Aggregate >= 5 or any single parameter == 3 -> HIGH (Urgent Medical Review)
      - Aggregate 1..4  -> MODERATE (Low-Medium Clinical Risk)
      - Aggregate 0     -> LOW (Normal Physiological Range)
    """
    if not vitals:
        return News2Assessment(
            score=0,
            risk_level="Normal Physiological Range",
            tier="LOW",
            alerts=[],
            has_vitals=False,
        )

    score = 0
    alerts: list[str] = []
    param_scores: dict[str, int] = {}
    has_red_score = False
    has_diastolic_crisis = False
    has_any = False

    # 1. Respiratory Rate (/min)
    rr = _to_float(vitals.get("rr"))
    if rr is not None:
        has_any = True
        if rr <= 8.0:
            pts = 3
            alerts.append(f"Critical Bradypnea ({rr:.0f} /min)")
        elif rr < 12.0:
            pts = 1
        elif rr <= 20.0:
            pts = 0
        elif rr <= 24.0:
            pts = 2
            alerts.append(f"Tachypnea ({rr:.0f} /min)")
        else:
            pts = 3
            alerts.append(f"Severe Tachypnea ({rr:.0f} /min)")
        score += pts
        param_scores["rr"] = pts
        if pts == 3:
            has_red_score = True

    # 2. SpO2 (%) — Scale 1
    spo2 = _to_float(vitals.get("spo2"))
    if spo2 is not None:
        has_any = True
        if spo2 <= 91.0:
            pts = 3
            alerts.append(f"Critical Hypoxia (SpO2 {spo2:.0f}%)")
        elif spo2 <= 93.0:
            pts = 2
            alerts.append(f"Hypoxia (SpO2 {spo2:.0f}%)")
        elif spo2 <= 95.0:
            pts = 1
        else:
            pts = 0
        score += pts
        param_scores["spo2"] = pts
        if pts == 3:
            has_red_score = True

    # 3. Systolic Blood Pressure (mmHg)
    bp_sys = _to_float(vitals.get("bp_sys"))
    if bp_sys is not None:
        has_any = True
        if bp_sys <= 90.0:
            pts = 3
            alerts.append(f"Hypotensive Shock (Systolic {bp_sys:.0f} mmHg)")
        elif bp_sys <= 100.0:
            pts = 2
            alerts.append(f"Hypotension (Systolic {bp_sys:.0f} mmHg)")
        elif bp_sys <= 110.0:
            pts = 1
        elif bp_sys < 220.0:
            pts = 0
            if bp_sys >= 180.0:
                alerts.append(f"Severe Hypertension (Systolic {bp_sys:.0f} mmHg)")
        else:
            pts = 3
            alerts.append(f"Hypertensive Crisis (Systolic {bp_sys:.0f} mmHg)")
        score += pts
        param_scores["bp_sys"] = pts
        if pts == 3:
            has_red_score = True

    # 4. Diastolic Blood Pressure (mmHg) — supplementary crisis check
    bp_dia = _to_float(vitals.get("bp_dia"))
    if bp_dia is not None:
        has_any = True
        if bp_dia >= 120.0:
            has_diastolic_crisis = True
            alerts.append(f"Hypertensive Crisis (Diastolic {bp_dia:.0f} mmHg)")
        elif bp_dia >= 110.0:
            alerts.append(f"Severe Diastolic Hypertension ({bp_dia:.0f} mmHg)")

    # 5. Heart Rate (BPM)
    hr = _to_float(vitals.get("hr"))
    if hr is not None:
        has_any = True
        if hr <= 40.0:
            pts = 3
            alerts.append(f"Critical Bradycardia ({hr:.0f} BPM)")
        elif hr <= 50.0:
            pts = 1
        elif hr <= 90.0:
            pts = 0
        elif hr <= 110.0:
            pts = 1
        elif hr <= 130.0:
            pts = 2
            alerts.append(f"Tachycardia ({hr:.0f} BPM)")
        else:
            pts = 3
            alerts.append(f"Severe Tachycardia ({hr:.0f} BPM)")
        score += pts
        param_scores["hr"] = pts
        if pts == 3:
            has_red_score = True

    # 6. Temperature (°C) — continuous ranges (no gaps between 35.0/35.1 etc.)
    temp = _to_float(vitals.get("temp"))
    if temp is not None:
        has_any = True
        if temp <= 35.0:
            pts = 3
            alerts.append(f"Hypothermia ({temp:.1f}°C)")
        elif temp <= 36.0:
            pts = 1
        elif temp <= 38.0:
            pts = 0
        elif temp <= 39.0:
            pts = 1
        else:
            pts = 2
            alerts.append(f"High Pyrexia / Fever ({temp:.1f}°C)")
        score += pts
        param_scores["temp"] = pts
        if pts == 3:
            has_red_score = True

    if score >= 7 or has_diastolic_crisis:
        tier = "CRITICAL"
        risk_level = "High Clinical Risk (Emergency Response)"
    elif score >= 5 or has_red_score:
        tier = "HIGH"
        risk_level = "Medium / Red-Score Clinical Risk (Urgent Medical Review)"
    elif score >= 1 or alerts:
        tier = "MODERATE"
        risk_level = "Low-Medium Clinical Risk (Clinical Assessment)"
    else:
        tier = "LOW"
        risk_level = "Normal Physiological Range"

    return News2Assessment(
        score=score,
        risk_level=risk_level,
        tier=tier,
        alerts=alerts,
        has_vitals=has_any,
        has_red_score=has_red_score,
        has_diastolic_crisis=has_diastolic_crisis,
        parameter_scores=param_scores,
    )
