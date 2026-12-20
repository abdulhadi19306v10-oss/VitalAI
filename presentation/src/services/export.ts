import type { ClinicalIntakeData, PredictResponse } from '../types/triage';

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
): string {
  const symNames = data.normalized_symptoms
    .map((k) => displayByKey[k] ?? k)
    .join(', ');
  const top = data.predictions[0];
  const lines: string[] = [
    'VitalAI Clinical Triage Note',
    `Urgency: ${data.triage.urgency.toUpperCase()} | Specialist: ${data.triage.specialist}`,
  ];
  if (data.triage.news2 && data.triage.news2.has_vitals) {
    lines.push(
      `NEWS2: ${data.triage.news2.score} (${data.triage.news2.tier}) — ${data.triage.news2.risk_level}`,
    );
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
  const news = data.triage.news2;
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

  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<title>VitalAI Clinical Triage Report</title>
<style>
  body { font-family: -apple-system, Segoe UI, sans-serif; color: #0F172A; margin: 28px; line-height: 1.45; }
  h1 { color: #0F766E; margin: 0 0 4px; font-size: 20px; }
  .meta { font-size: 12px; color: #475569; margin-bottom: 16px; border-bottom: 2px solid #0F766E; padding-bottom: 10px; }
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
    ${
      news && news.has_vitals
        ? `&nbsp;|&nbsp; <strong>NEWS2: ${news.score} (${escapeHtml(news.tier)})</strong>`
        : ''
    }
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
