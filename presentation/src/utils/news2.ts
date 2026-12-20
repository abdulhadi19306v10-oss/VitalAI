import { hasAnyVitals, type News2Summary, type VitalsInput } from '../types/triage';

/**
 * Exact client-side mirror of domain/logic/news2.py continuous thresholds
 * for instant bedside NEWS2 preview while clinicians type vitals.
 */
export function computeNews2Preview(vitals: VitalsInput): News2Summary {
  if (!hasAnyVitals(vitals)) {
    return {
      score: 0,
      risk_level: 'Normal Physiological Range',
      tier: 'LOW',
      alerts: [],
      has_vitals: false,
      has_red_score: false,
      parameter_scores: {},
    };
  }

  let score = 0;
  const alerts: string[] = [];
  const params: Record<string, number> = {};
  let hasRed = false;
  let hasDiaCrisis = false;

  if (vitals.rr != null) {
    const v = vitals.rr;
    let pts: number;
    if (v <= 8) {
      pts = 3;
      alerts.push(`Critical Bradypnea (${v.toFixed(0)} /min)`);
    } else if (v < 12) {
      pts = 1;
    } else if (v <= 20) {
      pts = 0;
    } else if (v <= 24) {
      pts = 2;
      alerts.push(`Tachypnea (${v.toFixed(0)} /min)`);
    } else {
      pts = 3;
      alerts.push(`Severe Tachypnea (${v.toFixed(0)} /min)`);
    }
    score += pts;
    params.rr = pts;
    if (pts === 3) hasRed = true;
  }

  if (vitals.spo2 != null) {
    const v = vitals.spo2;
    let pts: number;
    if (v <= 91) {
      pts = 3;
      alerts.push(`Critical Hypoxia (SpO2 ${v.toFixed(0)}%)`);
    } else if (v <= 93) {
      pts = 2;
      alerts.push(`Hypoxia (SpO2 ${v.toFixed(0)}%)`);
    } else if (v <= 95) {
      pts = 1;
    } else {
      pts = 0;
    }
    score += pts;
    params.spo2 = pts;
    if (pts === 3) hasRed = true;
  }

  if (vitals.bp_sys != null) {
    const v = vitals.bp_sys;
    let pts: number;
    if (v <= 90) {
      pts = 3;
      alerts.push(`Hypotensive Shock (${v.toFixed(0)} mmHg)`);
    } else if (v <= 100) {
      pts = 2;
      alerts.push(`Hypotension (${v.toFixed(0)} mmHg)`);
    } else if (v <= 110) {
      pts = 1;
    } else if (v < 220) {
      pts = 0;
      if (v >= 180) {
        alerts.push(`Severe Hypertension (${v.toFixed(0)} mmHg)`);
      }
    } else {
      pts = 3;
      alerts.push(`Hypertensive Crisis (${v.toFixed(0)} mmHg)`);
    }
    score += pts;
    params.bp_sys = pts;
    if (pts === 3) hasRed = true;
  }

  if (vitals.bp_dia != null) {
    const v = vitals.bp_dia;
    if (v >= 120) {
      hasDiaCrisis = true;
      alerts.push(`Hypertensive Crisis (Diastolic ${v.toFixed(0)} mmHg)`);
    } else if (v >= 110) {
      alerts.push(`Severe Diastolic HTN (${v.toFixed(0)} mmHg)`);
    }
  }

  if (vitals.hr != null) {
    const v = vitals.hr;
    let pts: number;
    if (v <= 40) {
      pts = 3;
      alerts.push(`Critical Bradycardia (${v.toFixed(0)} BPM)`);
    } else if (v <= 50) {
      pts = 1;
    } else if (v <= 90) {
      pts = 0;
    } else if (v <= 110) {
      pts = 1;
    } else if (v <= 130) {
      pts = 2;
      alerts.push(`Tachycardia (${v.toFixed(0)} BPM)`);
    } else {
      pts = 3;
      alerts.push(`Severe Tachycardia (${v.toFixed(0)} BPM)`);
    }
    score += pts;
    params.hr = pts;
    if (pts === 3) hasRed = true;
  }

  if (vitals.temp != null) {
    const v = vitals.temp;
    let pts: number;
    if (v <= 35) {
      pts = 3;
      alerts.push(`Hypothermia (${v.toFixed(1)}°C)`);
    } else if (v <= 36) {
      pts = 1;
    } else if (v <= 38) {
      pts = 0;
    } else if (v <= 39) {
      pts = 1;
    } else {
      pts = 2;
      alerts.push(`High Fever (${v.toFixed(1)}°C)`);
    }
    score += pts;
    params.temp = pts;
    if (pts === 3) hasRed = true;
  }

  let tier: News2Summary['tier'];
  let riskLevel: string;
  if (score >= 7 || hasDiaCrisis) {
    tier = 'CRITICAL';
    riskLevel = 'High Clinical Risk (Emergency Response)';
  } else if (score >= 5 || hasRed) {
    tier = 'HIGH';
    riskLevel = 'Medium / Red-Score Clinical Risk (Urgent Medical Review)';
  } else if (score >= 1 || alerts.length > 0) {
    tier = 'MODERATE';
    riskLevel = 'Low-Medium Clinical Risk (Clinical Assessment)';
  } else {
    tier = 'LOW';
    riskLevel = 'Normal Physiological Range';
  }

  return {
    score,
    risk_level: riskLevel,
    tier,
    alerts,
    has_vitals: true,
    has_red_score: hasRed,
    parameter_scores: params,
  };
}
