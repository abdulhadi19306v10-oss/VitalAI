import type { ClinicalIntakeData, PredictResponse } from '../types/triage';

const COMORBIDITY_LABELS: Record<string, string> = {
  diabetes: 'Diabetes Mellitus',
  hypertension: 'Hypertension',
  coronary_artery_disease: 'Coronary Artery Disease',
  asthma_copd: 'Asthma / COPD',
  immunocompromised: 'Immunocompromised',
};

const ALLERGY_LABELS: Record<string, string> = {
  aspirin_nsaid: 'Aspirin / NSAID Allergy',
  penicillin: 'Penicillin Allergy',
  contrast_dye: 'Contrast Dye Allergy',
};

const CONTRA_LABELS: Record<string, string> = {
  active_bleeding: 'Active Bleeding / Hemorrhage',
  anticoagulant_use: 'Anticoagulant Therapy (Blood Thinners)',
  peptic_ulcer: 'Peptic Ulcer Disease',
};

const ONSET_LABELS: Record<string, string> = {
  acute: 'Acute (Hours to Days)',
  hyperacute_sudden: 'Hyperacute / Sudden (Minutes)',
  subacute: 'Subacute (1–3 Weeks)',
  chronic: 'Chronic (> 1 Month)',
};

export function classifyBloodPressure(
  bpSys?: number | null,
  bpDia?: number | null,
): string | null {
  if (bpSys == null && bpDia == null) return null;
  if ((bpSys != null && bpSys >= 180) || (bpDia != null && bpDia >= 120)) {
    return 'Hypertensive Crisis';
  }
  if ((bpSys != null && bpSys >= 140) || (bpDia != null && bpDia >= 90)) {
    return 'High BP';
  }
  if ((bpSys != null && bpSys >= 125) || (bpDia != null && bpDia >= 83)) {
    return 'Elevated';
  }
  if ((bpSys != null && bpSys < 90) || (bpDia != null && bpDia < 60)) {
    return 'Low / Hypotensive';
  }
  return 'Normal';
}

function formatHistoryItems(context?: ClinicalIntakeData): string[] {
  if (!context) return [];
  const items = context.demographics.comorbidities.map(
    (k) => COMORBIDITY_LABELS[k] ?? k,
  );
  if (context.demographics.smoking === 'active') items.push('Active Smoker');
  if (context.demographics.smoking === 'former') items.push('Former Smoker');
  if (context.demographics.pregnancy) items.push('Pregnant');
  return items;
}

function formatSafetyItems(context?: ClinicalIntakeData): string[] {
  if (!context) return [];
  return [
    ...context.allergies.map((k) => ALLERGY_LABELS[k] ?? k),
    ...context.contraindications.map((k) => CONTRA_LABELS[k] ?? k),
  ];
}

function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function downloadBlob(blob: Blob, fileName: string): void {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = fileName;
  anchor.style.display = 'none';
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function formatClipboardSummary(
  data: PredictResponse,
  displayByKey: Record<string, string>,
  context?: ClinicalIntakeData,
): string {
  const symNames = data.normalized_symptoms
    .map((k) => displayByKey[k] ?? k)
    .join(', ');
  const top = data.predictions[0];
  const lines: string[] = [
    'VitalAI Clinical Triage Note',
    `Urgency: ${data.triage.urgency.toUpperCase()} | Specialist: ${data.triage.specialist}`,
  ];
  if (context) {
    const bpLabel = classifyBloodPressure(context.vitals.bp_sys, context.vitals.bp_dia);
    if (bpLabel) {
      lines.push(
        `BP: ${context.vitals.bp_sys ?? '--'}/${context.vitals.bp_dia ?? '--'} mmHg (${bpLabel})`,
      );
    }
    const hist = formatHistoryItems(context);
    if (hist.length > 0) lines.push(`Medical History: ${hist.join(', ')}`);
    const safety = formatSafetyItems(context);
    if (safety.length > 0) lines.push(`Allergies / Flags: ${safety.join(', ')}`);
  }
  lines.push(`Symptoms: ${symNames}`);
  if (top) {
    lines.push(
      `Primary Assessment: ${top.display_name} (${(top.probability * 100).toFixed(1)}%)`,
    );
  }
  if (data.triage.red_flags.length > 0) {
    lines.push(`Red Flags: ${data.triage.red_flags.join('; ')}`);
  }
  if (data.triage.contraindications.length > 0) {
    lines.push(`Contraindications: ${data.triage.contraindications.join('; ')}`);
  }
  if (data.triage.demographic_alerts.length > 0) {
    lines.push(`Risk Factors: ${data.triage.demographic_alerts.join('; ')}`);
  }
  lines.push(`Reasoning: ${data.primary_reasoning}`);
  if (data.predictions.length > 1) {
    lines.push(
      `Differentials: ${data.predictions
        .slice(1)
        .map((c) => `${c.display_name} (${(c.probability * 100).toFixed(1)}%)`)
        .join(', ')}`,
    );
  }
  if (data.triage.immediate_actions.length > 0) {
    lines.push(`Next Steps: ${data.triage.immediate_actions.join(' | ')}`);
  }
  return lines.join('\n');
}

export function buildPrintableReportHtml(
  data: PredictResponse,
  displayByKey: Record<string, string>,
  context: ClinicalIntakeData,
): string {
  const symNames = data.normalized_symptoms
    .map((k) => displayByKey[k] ?? k)
    .join(', ');
  const demo = context.demographics;
  const pName = demo.name.trim() || 'Patient';
  const now = new Date().toISOString().slice(0, 16).replace('T', ' ');

  const predRows = data.predictions
    .map(
      (p) =>
        `<tr><td>#${p.rank} ${escapeHtml(p.display_name)}</td>` +
        `<td>${(p.probability * 100).toFixed(1)}%</td>` +
        `<td>${escapeHtml(p.base_urgency)}</td>` +
        `<td>${escapeHtml(p.reasoning_summary)}</td></tr>`,
    )
    .join('');

  const actionsLi = data.triage.immediate_actions
    .map((a) => `<li>${escapeHtml(a)}</li>`)
    .join('');

  const alertsLi = [
    ...data.triage.red_flags.map(
      (e) => `<strong>RED FLAG:</strong> ${escapeHtml(e)}`,
    ),
    ...data.triage.contraindications.map(
      (e) => `<strong>CONTRAINDICATION:</strong> ${escapeHtml(e)}`,
    ),
    ...data.triage.demographic_alerts.map(
      (e) => `<strong>PATIENT RISK:</strong> ${escapeHtml(e)}`,
    ),
  ]
    .map((x) => `<li>${x}</li>`)
    .join('');

  const traceLi = data.inference_trace
    .map(
      (t) =>
        `<li><code>${escapeHtml(t.rule_name)}</code>: ${escapeHtml(t.explanation)}</li>`,
    )
    .join('');

  const bpLabel = classifyBloodPressure(context.vitals.bp_sys, context.vitals.bp_dia);
  const bpSnapshot = bpLabel
    ? `<strong>BP ${context.vitals.bp_sys ?? '--'}/${context.vitals.bp_dia ?? '--'} mmHg (${escapeHtml(bpLabel)})</strong>`
    : 'Not checked';

  const historyItems = formatHistoryItems(context);
  const historySnapshot =
    historyItems.length > 0 ? escapeHtml(historyItems.join(', ')) : 'None reported';

  const safetyItems = formatSafetyItems(context);
  const safetySnapshot =
    safetyItems.length > 0
      ? `<span style="color:#B91C1C;font-weight:700;">${escapeHtml(safetyItems.join(', '))}</span>`
      : 'No known allergies / contraindications';

  const onsetText = ONSET_LABELS[context.chronology.onset] ?? context.chronology.onset;
  const durationText = context.chronology.duration.trim();
  const chronologySnapshot = durationText
    ? `${escapeHtml(onsetText)} — ${escapeHtml(durationText)}`
    : escapeHtml(onsetText);

  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<title>VitalAI Clinical Triage Report</title>
<style>
  body { font-family: -apple-system, Segoe UI, sans-serif; color: #0F172A; margin: 28px; line-height: 1.45; }
  h1 { color: #0F766E; margin: 0 0 4px; font-size: 20px; }
  .meta { font-size: 12px; color: #475569; margin-bottom: 14px; border-bottom: 2px solid #0F766E; padding-bottom: 10px; }
  .snapshot { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-bottom: 14px; }
  .snap-card { border: 1px solid #CBD5E1; border-radius: 7px; padding: 8px 11px; background: #FFFFFF; font-size: 12px; }
  .snap-label { font-size: 10px; text-transform: uppercase; letter-spacing: 0.45px; color: #64748B; font-weight: 700; margin-bottom: 2px; }
  .banner { padding: 12px 14px; border: 1.5px solid #0F766E; border-radius: 8px; background: #F8FAFC; margin-bottom: 14px; }
  h2 { font-size: 13px; text-transform: uppercase; letter-spacing: 0.4px; color: #0F766E; margin: 14px 0 6px; }
  table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
  th, td { border: 1px solid #CBD5E1; padding: 6px 8px; text-align: left; }
  th { background: #F1F5F9; }
  ul { margin: 4px 0 10px 18px; font-size: 12.5px; }
  .sig { margin-top: 28px; border-top: 1px solid #94A3B8; padding-top: 10px; display: flex; justify-content: space-between; font-size: 12px; gap: 12px; flex-wrap: wrap; }
  .disc { margin-top: 14px; font-size: 11px; color: #64748B; text-align: center; }
</style>
</head>
<body>
  <h1>VitalAI — Clinical Decision Support &amp; Triage Report</h1>
  <div class="meta">
    Patient: <strong>${escapeHtml(pName)}</strong>
    &nbsp;|&nbsp; Age/Sex: ${demo.age ?? '--'} / ${escapeHtml(demo.sex)}
    &nbsp;|&nbsp; Generated: ${now}
  </div>
  <h2>Doctor's Bird's-Eye Patient Snapshot</h2>
  <div class="snapshot">
    <div class="snap-card">
      <div class="snap-label">Blood Pressure (BP)</div>
      <div>${bpSnapshot}</div>
    </div>
    <div class="snap-card">
      <div class="snap-label">Medical History</div>
      <div>${historySnapshot}</div>
    </div>
    <div class="snap-card">
      <div class="snap-label">Allergies &amp; Contraindications</div>
      <div>${safetySnapshot}</div>
    </div>
    <div class="snap-card">
      <div class="snap-label">Onset &amp; Duration</div>
      <div>${chronologySnapshot}</div>
    </div>
  </div>
  <div class="banner">
    <div><strong>TRIAGE URGENCY:</strong> ${escapeHtml(data.triage.urgency.toUpperCase())} &nbsp;—&nbsp; <strong>Specialist:</strong> ${escapeHtml(data.triage.specialist)}</div>
    <div style="margin-top:4px;"><strong>Symptoms:</strong> ${escapeHtml(symNames)}</div>
    <div style="margin-top:4px;"><strong>Rationale:</strong> ${escapeHtml(data.primary_reasoning)}</div>
  </div>
  ${alertsLi ? `<h2>Clinical Alerts &amp; Contraindications</h2><ul>${alertsLi}</ul>` : ''}
  <h2>Immediate Action Protocol</h2>
  <ul>${actionsLi}</ul>
  <h2>Ranked Differential Diagnosis</h2>
  <table><thead><tr><th>Condition</th><th>Probability</th><th>Base Urgency</th><th>Reasoning</th></tr></thead><tbody>${predRows}</tbody></table>
  <h2>First-Order Logic Inference Trace (${data.inference_trace.length} Rules)</h2>
  <ul>${traceLi}</ul>
  <div class="sig">
    <div>Attending Physician: ____________________________</div>
    <div>License / Reg: ____________________</div>
    <div>Date: ______________</div>
  </div>
  <div class="disc">${escapeHtml(data.disclaimer)}</div>
</body>
</html>`;
}

export function printClinicalReport(
  htmlContent: string,
  fileName = 'vitalai_clinical_report.html',
): string {
  const popup = window.open('', '_blank', 'width=900,height=780');
  if (popup) {
    popup.document.open();
    popup.document.write(htmlContent);
    popup.document.close();
    popup.focus();
    popup.print();
    return 'Opened printable clinical report';
  }
  try {
    const iframe = document.createElement('iframe');
    iframe.style.position = 'fixed';
    iframe.style.right = '0';
    iframe.style.bottom = '0';
    iframe.style.width = '0';
    iframe.style.height = '0';
    iframe.style.border = '0';
    iframe.srcdoc = htmlContent;
    iframe.onload = () => {
      try {
        iframe.contentWindow?.focus();
        iframe.contentWindow?.print();
      } catch {
        // Fallback download handled outside if synchronous throw occurs
      } finally {
        window.setTimeout(() => iframe.remove(), 1500);
      }
    };
    document.body.appendChild(iframe);
    return 'Opened printable clinical report';
  } catch {
    const blob = new Blob([htmlContent], { type: 'text/html;charset=utf-8' });
    downloadBlob(blob, fileName);
    return `Downloaded printable report ${fileName}`;
  }
}
