import {
  DEFAULT_RATES,
  DEFAULT_RATES_DATE,
  evaluateTape,
  convertCurrency,
  formatNumber,
  prettifyExpression,
} from './engine.js';
import { audio } from './audio.js';

const STORAGE_KEY = 'kalk_modern_v3';
const THEMES = ['graphite', 'paper', 'midnight', 'moss', 'ceramic', 'ink'];
// régi (AI-generált) témanevek → új témák
const THEME_MIGRATION = { obsidian: 'graphite', volt: 'moss', titanium: 'ceramic', rose: 'midnight' };
const CURRENCIES = ['HUF', 'EUR', 'USD', 'GBP', 'CHF'];

function uid() {
  return Math.random().toString(36).slice(2, 9);
}

function isCurrentlyWeekend() {
  const day = new Date().getDay();
  return day === 0 || day === 6;
}

function createInitialSheets() {
  const now = Date.now();
  return [
    {
      id: 'sheet-roma',
      title: 'Római hétvége',
      baseCurrency: 'HUF',
      updatedAt: now - 1000 * 60 * 12,
      lines: [
        { id: uid(), label: 'repjegy', expr: '48500 * 2', currency: 'HUF' },
        { id: uid(), label: 'szállás', expr: '185 * 3', currency: 'EUR' },
        { id: uid(), label: 'étterem', expr: '95 + 64', currency: 'EUR' },
        { id: uid(), label: 'összesen', expr: 'repjegy + szállás + étterem', currency: 'HUF' },
        { id: uid(), label: 'fejenként', expr: 'összesen / 2', currency: 'HUF' },
      ],
    },
    {
      id: 'sheet-afa',
      title: 'Számla & ÁFA (27%)',
      baseCurrency: 'HUF',
      updatedAt: now - 1000 * 60 * 60 * 4,
      lines: [
        { id: uid(), label: 'fejlesztés', expr: '320000', currency: 'HUF' },
        { id: uid(), label: 'design', expr: '140000', currency: 'HUF' },
        { id: uid(), label: 'nettó', expr: 'fejlesztés + design', currency: 'HUF' },
        { id: uid(), label: 'bruttó', expr: 'nettó + 27%', currency: 'HUF' },
        { id: uid(), label: 'áfa', expr: 'bruttó - nettó', currency: 'HUF' },
      ],
    },
    {
      id: 'sheet-quick',
      title: 'Gyors számítás',
      baseCurrency: 'HUF',
      updatedAt: now - 1000 * 60 * 60 * 26,
      lines: [],
    },
  ];
}

function loadState() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (parsed && Array.isArray(parsed.sheets) && parsed.sheets.length > 0) {
        return {
          mode: parsed.mode || 'calc',
          sheets: parsed.sheets,
          activeSheetId: parsed.activeSheetId || parsed.sheets[0].id,
          theme: THEME_MIGRATION[parsed.theme] || parsed.theme || 'graphite',
          sound: parsed.sound || 'crisp',
          rates: parsed.ratesUpdatedAt ? { ...DEFAULT_RATES, ...(parsed.rates || {}) } : { ...DEFAULT_RATES },
          ratesUpdatedAt: parsed.ratesUpdatedAt || null,
          ratesFetchedAt: parsed.ratesFetchedAt || 0,
          fx: {
            amountStr: '1000',
            from: 'EUR',
            to: 'HUF',
            timeframe: '1M',
            feePct: 0,
            ...(parsed.fx || {}),
          },
        };
      }
    }
  } catch {
    // ignore
  }
  const sheets = createInitialSheets();
  return {
    mode: 'calc',
    sheets,
    activeSheetId: sheets[0].id,
    theme: 'graphite',
    sound: 'crisp',
    rates: { ...DEFAULT_RATES },
    ratesUpdatedAt: null,
    ratesFetchedAt: 0,
    fx: {
      amountStr: '1000',
      from: 'EUR',
      to: 'HUF',
      timeframe: '1M',
      feePct: 0,
    },
  };
}

let state = loadState();
let editingLineId = null;
let draftLine = { label: '', expr: '', currency: null };
let prevEvaluatedValues = new Map();
let toastTimer = null;

function saveState() {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // ignore
  }
}

function getActiveSheet() {
  return state.sheets.find((s) => s.id === state.activeSheetId) || state.sheets[0];
}

const dom = {
  html: document.documentElement,
  sbTime: document.getElementById('sb-time'),
  sheetsCount: document.getElementById('sheets-count'),
  modeTabs: document.querySelectorAll('.mode-tab'),
  views: {
    calc: document.getElementById('view-calc'),
    fx: document.getElementById('view-fx'),
    history: document.getElementById('view-history'),
  },
  // Calc DOM
  sheetTitleInput: document.getElementById('sheet-title-input'),
  btnCurrency: document.getElementById('btn-currency'),
  tapeList: document.getElementById('tape-list'),
  activeLineIndex: document.getElementById('active-line-index'),
  activeLabelInput: document.getElementById('active-label-input'),
  btnLineCurrency: document.getElementById('btn-line-currency'),
  btnCopyResult: document.getElementById('btn-copy-result'),
  activeExprInput: document.getElementById('active-expr-input'),
  liveConversions: document.getElementById('live-conversions'),
  activeResultValue: document.getElementById('active-result-value'),
  contextChips: document.getElementById('context-chips'),
  keypad: document.getElementById('keypad'),
  keyClear: document.getElementById('key-clear'),
  // FX DOM
  fxChartPair: document.getElementById('fx-chart-pair'),
  fxChartDelta: document.getElementById('fx-chart-delta'),
  fxRateDate: document.getElementById('fx-rate-date'),
  fxChartRate: document.getElementById('fx-chart-rate'),
  fxChartUnit: document.getElementById('fx-chart-unit'),
  fxScrubDate: document.getElementById('fx-scrub-date'),
  fxChartWrap: document.getElementById('fx-chart-wrap'),
  fxChartSvg: document.getElementById('fx-chart-svg'),
  fxCrosshair: document.getElementById('fx-crosshair'),
  fxDot: document.getElementById('fx-dot'),
  fxTfRow: document.getElementById('fx-tf-row'),
  fxRangeFill: document.getElementById('fx-range-fill'),
  fxRangeThumb: document.getElementById('fx-range-thumb'),
  fxStatMin: document.getElementById('fx-stat-min'),
  fxStatAvg: document.getElementById('fx-stat-avg'),
  fxStatMax: document.getElementById('fx-stat-max'),
  fxFromTrigger: document.getElementById('fx-from-trigger'),
  fxFromSym: document.getElementById('fx-from-sym'),
  fxFromCode: document.getElementById('fx-from-code'),
  fxFromName: document.getElementById('fx-from-name'),
  fxToTrigger: document.getElementById('fx-to-trigger'),
  fxToSym: document.getElementById('fx-to-sym'),
  fxToCode: document.getElementById('fx-to-code'),
  fxToName: document.getElementById('fx-to-name'),
  currencyModal: document.getElementById('currency-modal'),
  currencyBackdrop: document.getElementById('currency-backdrop'),
  btnCloseCurrency: document.getElementById('btn-close-currency'),
  currencyPickerList: document.getElementById('currency-picker-list'),
  fxSwapBtn: document.getElementById('fx-swap-btn'),
  fxFromAmount: document.getElementById('fx-from-amount'),
  fxToAmount: document.getElementById('fx-to-amount'),
  fxFeePct: document.getElementById('fx-fee-pct'),
  fxBtnRefresh: document.getElementById('fx-btn-refresh'),
  fxBtnSendCalc: document.getElementById('fx-btn-send-calc'),
  fxKeypad: document.getElementById('fx-keypad'),
  // History DOM
  historySearch: document.getElementById('history-search'),
  btnNewSheet: document.getElementById('btn-new-sheet'),
  historyList: document.getElementById('history-list'),
  // Settings DOM
  btnSettings: document.getElementById('btn-settings'),
  settingsModal: document.getElementById('settings-modal'),
  settingsBackdrop: document.getElementById('settings-backdrop'),
  btnCloseSettings: document.getElementById('btn-close-settings'),
  themeGrid: document.getElementById('theme-grid'),
  soundSegmented: document.getElementById('sound-segmented'),
  rateEur: document.getElementById('rate-eur'),
  rateUsd: document.getElementById('rate-usd'),
  rateGbp: document.getElementById('rate-gbp'),
  rateChf: document.getElementById('rate-chf'),
  btnFetchRates: document.getElementById('btn-fetch-rates'),
  rateStatus: document.getElementById('rate-status'),
  toast: document.getElementById('toast'),
};

function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function showToast(msg) {
  dom.toast.textContent = msg;
  dom.toast.classList.add('is-visible');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => dom.toast.classList.remove('is-visible'), 1700);
}

function copyText(text, toastLabel) {
  if (!text) return;
  audio.play('copy');
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(text).catch(() => {});
  }
  showToast(toastLabel || `Másolva: ${text}`);
}

function updateClock() {
  const d = new Date();
  dom.sbTime.textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

/* ==========================================================================
   Mode Switching
   ========================================================================== */

function moveTabIndicator() {
  const ind = document.getElementById('tab-indicator');
  const active = document.querySelector('.mode-tab.active');
  if (!ind || !active) return;
  ind.style.width = `${active.offsetWidth}px`;
  ind.style.transform = `translateX(${active.offsetLeft}px)`;
}
window.addEventListener('resize', moveTabIndicator);

/** Gépelt billentyűhöz tartozó képernyő-gomb rövid benyomása. */
function flashKey(selector) {
  const el = document.querySelector(selector);
  if (!el) return;
  el.classList.add('flash');
  setTimeout(() => el.classList.remove('flash'), 120);
}

function pop(el) {
  if (!el) return;
  el.classList.remove('pop');
  void el.offsetWidth;
  el.classList.add('pop');
}

function setMode(mode) {
  state.mode = mode;
  dom.modeTabs.forEach((btn) => {
    const active = btn.dataset.mode === mode;
    btn.classList.toggle('active', active);
    btn.setAttribute('aria-selected', String(active));
  });
  Object.entries(dom.views).forEach(([k, el]) => {
    el.classList.toggle('active', k === mode);
  });
  moveTabIndicator();
  const header = document.querySelector('.mode-header');
  header.classList.add('bump');
  setTimeout(() => header.classList.remove('bump'), 380);
  saveState();
  if (mode === 'calc') renderCalc({ scrollBottom: true });
  if (mode === 'fx') renderFx();
  if (mode === 'history') renderHistoryList(dom.historySearch.value);
}

/* ==========================================================================
   MODE 1: Calculator & Editable Tape
   ========================================================================== */

function getWorkingLine() {
  const sheet = getActiveSheet();
  if (editingLineId) {
    const found = sheet.lines.find((l) => l.id === editingLineId);
    if (found) return found;
    editingLineId = null;
  }
  return draftLine;
}

function setWorkingExpr(newExpr) {
  const sheet = getActiveSheet();
  const line = getWorkingLine();
  line.expr = newExpr;
  sheet.updatedAt = Date.now();
  saveState();
  renderCalc({ flashChanged: Boolean(editingLineId) });
}

function getEvaluatedWithDraft(sheet) {
  const linesToEval = editingLineId
    ? sheet.lines
    : [
        ...sheet.lines,
        {
          id: '__draft__',
          label: draftLine.label,
          expr: draftLine.expr,
          currency: draftLine.currency || sheet.baseCurrency,
        },
      ];
  return evaluateTape(linesToEval, sheet.baseCurrency, state.rates);
}

function renderCalc({ flashChanged = false, scrollBottom = false } = {}) {
  const sheet = getActiveSheet();
  const evaluated = getEvaluatedWithDraft(sheet);

  dom.sheetsCount.textContent = state.sheets.length;
  if (document.activeElement !== dom.sheetTitleInput) {
    dom.sheetTitleInput.value = sheet.title;
  }

  const tapeRows = editingLineId ? evaluated : evaluated.slice(0, -1);
  const activeEval = editingLineId
    ? evaluated.find((r) => r.id === editingLineId)
    : evaluated[evaluated.length - 1];

  if (tapeRows.length === 0) {
    dom.tapeList.innerHTML = `<div class="tape-empty"></div>`;
  } else {
    dom.tapeList.innerHTML = tapeRows
      .map((row) => {
        const isEditing = row.id === editingLineId;
        const prevVal = prevEvaluatedValues.get(row.id);
        const didChange =
          flashChanged &&
          !isEditing &&
          prevVal !== undefined &&
          row.value !== null &&
          Math.abs(prevVal - row.value) > 1e-6;

        const labelHtml = row.label ? `<span class="tape-label-tag">${escapeHtml(row.label)}</span>` : '';
        const prettyExpr = prettifyExpression(row.expr) || '0';
        const valText =
          row.value !== null
            ? formatNumber(row.value, { currency: row.currency })
            : row.error && row.error !== 'incomplete'
              ? row.error
              : '—';
        const valClass =
          row.value === null && row.error && row.error !== 'incomplete'
            ? 'tape-val is-error'
            : 'tape-val';

        return `
          <div class="tape-row ${isEditing ? 'is-editing' : ''} ${didChange ? 'recalc-flash' : ''}" data-line-id="${row.id}" role="listitem">
            <div class="tape-main">
              ${labelHtml}
              <span class="tape-expr-text mono">${escapeHtml(prettyExpr)}</span>
            </div>
            <div class="tape-right">
              <span class="${valClass}">${escapeHtml(valText)}</span>
              <button class="tape-del-btn" data-delete-line="${row.id}" title="Sor törlése" aria-label="Sor törlése">×</button>
            </div>
          </div>
        `;
      })
      .join('');
  }

  prevEvaluatedValues.clear();
  for (const r of tapeRows) {
    if (r.value !== null) prevEvaluatedValues.set(r.id, r.value);
  }
  if (scrollBottom) {
    dom.tapeList.scrollTop = dom.tapeList.scrollHeight;
  }

  const workingLine = getWorkingLine();
  const activeCurrency = workingLine.currency || sheet.baseCurrency;
  dom.btnLineCurrency.textContent = activeCurrency;

  if (document.activeElement !== dom.activeLabelInput) {
    dom.activeLabelInput.value = workingLine.label || '';
  }
  if (document.activeElement !== dom.activeExprInput) {
    dom.activeExprInput.value = prettifyExpression(workingLine.expr || '');
  }

  const lastCommitted = tapeRows.length > 0 ? tapeRows[tapeRows.length - 1] : null;
  let displayVal = activeEval && activeEval.value !== null ? activeEval.value : null;
  let displayCurr = activeCurrency;

  if (displayVal === null && !workingLine.expr && lastCommitted && lastCommitted.value !== null) {
    displayVal = lastCommitted.value;
    displayCurr = lastCommitted.currency;
  }

  const formattedHero =
    displayVal !== null
      ? formatNumber(displayVal, { currency: displayCurr })
      : activeEval && activeEval.error && activeEval.error !== 'incomplete'
        ? activeEval.error
        : formatNumber(0, { currency: activeCurrency });

  dom.activeResultValue.textContent = formattedHero;
  dom.activeResultValue.classList.remove('compact-lg', 'compact-xl');
  if (formattedHero.length > 14) dom.activeResultValue.classList.add('compact-xl');
  else if (formattedHero.length > 10) dom.activeResultValue.classList.add('compact-lg');

  dom.keyClear.textContent = workingLine.expr ? 'C' : 'AC';
  renderContextChips(tapeRows);
}

function renderContextChips(tapeRows) {
  const namedVars = [];
  const seen = new Set();
  for (const r of tapeRows) {
    if (r.id === editingLineId) break;
    if (r.varName && !seen.has(r.varName)) {
      seen.add(r.varName);
      namedVars.push({ varName: r.varName, label: r.label });
    }
  }

  const varHtml = namedVars
    .map((v) => `<button class="ctx-chip is-var" data-insert-var="${escapeHtml(v.varName)}">${escapeHtml(v.label)}</button>`)
    .join('');

  const toolsHtml = `
    <button class="ctx-chip" data-action="vat-add">+27%</button>
    <button class="ctx-chip" data-action="vat-net">Nettó</button>
  `;

  dom.contextChips.innerHTML = toolsHtml + varHtml;
}

function insertIntoExpr(token) {
  const line = getWorkingLine();
  let expr = line.expr || '';
  const isOp = ['+', '-', '*', '/'].includes(token);

  if (!expr && isOp && getActiveSheet().lines.length > 0 && !editingLineId) {
    expr = 'előző';
  }
  if (isOp && /[+\-*/]\s*$/.test(expr)) {
    expr = expr.replace(/[+\-*/]\s*$/, ` ${token} `);
  } else if (isOp) {
    expr = `${expr} ${token} `;
  } else {
    expr = `${expr}${token}`;
  }
  setWorkingExpr(expr.replace(/\s+/g, ' ').trimStart());
}

function insertVariable(varName) {
  const line = getWorkingLine();
  let expr = (line.expr || '').trim();
  if (expr && /[\p{L}\p{N})%]$/u.test(expr)) expr = `${expr} + ${varName}`;
  else if (expr) expr = `${expr} ${varName}`;
  else expr = varName;
  audio.play('tick');
  setWorkingExpr(expr);
}

function applyQuickOp(opStr) {
  const line = getWorkingLine();
  let expr = (line.expr || '').trim();
  if (!expr) {
    if (getActiveSheet().lines.length > 0 && !editingLineId) expr = `előző ${opStr}`;
    else return;
  } else if (/[+\-]/.test(expr) && opStr.startsWith('/')) {
    expr = `(${expr}) ${opStr}`;
  } else {
    expr = `${expr} ${opStr}`;
  }
  audio.play('op');
  setWorkingExpr(expr);
}

function applyVatAdd() {
  const line = getWorkingLine();
  let expr = (line.expr || '').trim();
  if (!expr) {
    if (getActiveSheet().lines.length > 0 && !editingLineId) expr = 'előző + 27%';
    else return;
  } else {
    expr = `${expr} + 27%`;
  }
  audio.play('op');
  setWorkingExpr(expr);
  showToast('+27% ÁFA hozzáadva');
}

function applyVatNet() {
  const line = getWorkingLine();
  let expr = (line.expr || '').trim();
  if (!expr) {
    if (getActiveSheet().lines.length > 0 && !editingLineId) expr = 'előző / 1.27';
    else return;
  } else if (/[+\-*/]/.test(expr)) {
    expr = `(${expr}) / 1.27`;
  } else {
    expr = `${expr} / 1.27`;
  }
  audio.play('op');
  setWorkingExpr(expr);
  showToast('Nettó (÷ 1,27)');
}

function handleCalcBackspace() {
  const line = getWorkingLine();
  let expr = (line.expr || '').trimEnd();
  if (!expr) return;
  if (/[\p{L}_]+$/u.test(expr)) expr = expr.replace(/[\p{L}_]+$/u, '').trimEnd();
  else expr = expr.slice(0, -1).trimEnd();
  audio.play('delete');
  setWorkingExpr(expr);
}

function handleCalcClear() {
  const line = getWorkingLine();
  audio.play('delete');
  if (line.expr) {
    setWorkingExpr('');
  } else if (editingLineId) {
    editingLineId = null;
    renderCalc();
  } else {
    const sheet = getActiveSheet();
    if (sheet.lines.length > 0) {
      sheet.lines = [];
      sheet.updatedAt = Date.now();
      saveState();
      renderCalc();
      showToast('Lap kiürítve');
    }
  }
}

function handleCalcCommit() {
  const sheet = getActiveSheet();
  audio.play('equals');
  pop(dom.activeResultValue);
  flashKey('[data-action="commit"]');
  if (editingLineId) {
    editingLineId = null;
    saveState();
    renderCalc({ scrollBottom: true });
    return;
  }
  const expr = (draftLine.expr || '').trim();
  if (!expr) return;
  sheet.lines.push({
    id: uid(),
    label: (draftLine.label || '').trim(),
    expr,
    currency: draftLine.currency || sheet.baseCurrency,
  });
  sheet.updatedAt = Date.now();
  draftLine = { label: '', expr: '', currency: null };
  saveState();
  renderCalc({ scrollBottom: true });
}

/* ==========================================================================
   MODE 2: Clean Trading Terminal Chart + Minimalist FX Converter
   ========================================================================== */

let currentChartPoints = [];

function parseFxAmount(str) {
  const clean = String(str || '0').replace(',', '.');
  const n = parseFloat(clean);
  return Number.isFinite(n) ? n : 0;
}

function formatFxInputDisplay(str) {
  if (!str) return '0';
  const [intPart, decPart] = str.split(',');
  const formattedInt = (intPart || '0').replace(/\B(?=(\d{3})+(?!\d))/g, '\u202F');
  return decPart !== undefined ? `${formattedInt},${decPart}` : formattedInt;
}

// Valódi EKB-előzmény (frankfurter.dev), páronként+idősávonként gyorsítótárazva.
// Amíg nincs adat (betöltés / offline), egyenes vonal az aktuális árfolyamon —
// árfolyam-mozgást SOHA nem találunk ki.
const historyCache = new Map();
const historyPending = new Set();
const TF_DAYS = { '1W': 7, '1M': 30, '3M': 91, '1Y': 365 };

async function loadHistory(from, to, timeframe) {
  const key = `${from}-${to}-${timeframe}`;
  if (from === to || historyCache.has(key) || historyPending.has(key)) return;
  historyPending.add(key);
  try {
    const start = new Date(Date.now() - (TF_DAYS[timeframe] || 30) * 86400000).toISOString().slice(0, 10);
    const res = await fetch(`https://api.frankfurter.dev/v1/${start}..?from=${from}&to=${to}`);
    if (!res.ok) throw new Error('HTTP');
    const data = await res.json();
    const pts = Object.keys(data.rates || {})
      .sort()
      .map((d) => ({ date: d, rate: data.rates[d][to] }))
      .filter((p) => Number.isFinite(p.rate));
    if (pts.length >= 2) historyCache.set(key, pts);
  } catch {
    // offline: marad az egyenes helykitöltő
  } finally {
    historyPending.delete(key);
  }
  if (state.fx.from === from && state.fx.to === to && state.fx.timeframe === timeframe && historyCache.has(key)) {
    renderFx();
  }
}

function buildChartPoints(from, to, timeframe) {
  const key = `${from}-${to}-${timeframe}`;
  if (historyCache.has(key)) return { pts: historyCache.get(key), placeholder: false };
  loadHistory(from, to, timeframe);
  const currentRate = (state.rates[from] || 1) / (state.rates[to] || 1);
  const today = new Date().toISOString().slice(0, 10);
  return {
    pts: [{ date: today, rate: currentRate }, { date: today, rate: currentRate }],
    placeholder: true,
  };
}

function renderFxChart(from, to, timeframe) {
  const { pts, placeholder } = buildChartPoints(from, to, timeframe);
  currentChartPoints = pts;

  const first = pts[0].rate;
  const last = pts[pts.length - 1].rate;
  const minR = Math.min(...pts.map((p) => p.rate));
  const maxR = Math.max(...pts.map((p) => p.rate));
  const avgR = pts.reduce((s, p) => s + p.rate, 0) / pts.length;
  const pct = first > 0 ? ((last - first) / first) * 100 : 0;
  const isUp = pct >= 0;
  const offline = !navigator.onLine;
  const decimals = to === 'HUF' ? 2 : 4;

  const css = getComputedStyle(document.documentElement);
  const colorVar = placeholder ? 'var(--ink-muted)' : isUp ? 'var(--green)' : 'var(--danger)';
  const strokeHex = (placeholder ? css.getPropertyValue('--ink-muted') : isUp ? css.getPropertyValue('--green') : css.getPropertyValue('--danger')).trim();

  dom.fxChartPair.textContent = `${from} / ${to}`;
  dom.fxChartDelta.textContent = placeholder
    ? (offline ? 'nincs előzmény (offline)' : 'előzmény betöltése…')
    : `${isUp ? '+' : ''}${pct.toFixed(2).replace('.', ',')}%`;
  dom.fxChartDelta.className = `chart-delta mono ${placeholder ? '' : isUp ? 'is-up' : 'is-down'}`;
  dom.fxChartRate.textContent = formatNumber(last, { maxDecimals: decimals });
  dom.fxChartUnit.textContent = to === 'HUF' ? 'Ft' : to;
  dom.fxScrubDate.textContent = '';
  dom.fxRateDate.textContent = state.ratesUpdatedAt || `beépített · EKB ${DEFAULT_RATES_DATE}`;

  dom.fxStatMin.textContent = formatNumber(minR, { maxDecimals: decimals });
  dom.fxStatAvg.textContent = formatNumber(avgR, { maxDecimals: decimals });
  dom.fxStatMax.textContent = formatNumber(maxR, { maxDecimals: decimals });

  const rangePos = maxR > minR ? Math.min(1, Math.max(0, (last - minR) / (maxR - minR))) : 0.5;
  dom.fxRangeFill.style.width = `${(rangePos * 100).toFixed(1)}%`;
  dom.fxRangeFill.style.background = colorVar;
  dom.fxRangeThumb.style.left = `${(rangePos * 100).toFixed(1)}%`;
  dom.fxRangeThumb.style.background = colorVar;
  dom.fxDot.style.background = colorVar;

  // Build crisp SVG curve + gradient area + dashed baseline
  const W = 320;
  const H = 96;
  const padY = 8;
  const span = Math.max(maxR - minR, last * 0.002);
  const yOf = (r) => H - padY - ((r - minR) / span) * (H - padY * 2);
  const xOf = (i) => (i / Math.max(1, pts.length - 1)) * W;

  const coords = pts.map((p, i) => ({ x: xOf(i), y: yOf(p.rate), ...p }));
  let linePath = `M ${coords[0].x.toFixed(1)} ${coords[0].y.toFixed(1)}`;
  for (let i = 1; i < coords.length; i++) {
    const prev = coords[i - 1];
    const curr = coords[i];
    const cx = ((prev.x + curr.x) / 2).toFixed(1);
    linePath += ` Q ${prev.x.toFixed(1)} ${prev.y.toFixed(1)}, ${cx} ${((prev.y + curr.y) / 2).toFixed(1)}`;
  }
  const endPt = coords[coords.length - 1];
  linePath += ` L ${endPt.x.toFixed(1)} ${endPt.y.toFixed(1)}`;

  const areaPath = `${linePath} L ${W} ${H} L 0 ${H} Z`;
  const openY = yOf(first).toFixed(1);

  dom.fxChartSvg.innerHTML = `
    <defs>
      <linearGradient id="fxGrad" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stop-color="${strokeHex}" stop-opacity="0.32" />
        <stop offset="100%" stop-color="${strokeHex}" stop-opacity="0.0" />
      </linearGradient>
    </defs>
    <line x1="0" y1="${openY}" x2="${W}" y2="${openY}" stroke="currentColor" stroke-opacity="0.2" stroke-dasharray="4 4" stroke-width="1" />
    <path class="area" d="${areaPath}" fill="url(#fxGrad)" />
    <path class="line" d="${linePath}" fill="none" stroke="${strokeHex}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" />
    <circle cx="${endPt.x.toFixed(1)}" cy="${endPt.y.toFixed(1)}" r="3.5" fill="${strokeHex}" />
  `;

  dom.fxChartSvg._coords = coords;
}

const CURRENCY_INFO = {
  EUR: { sym: '€', name: 'Euro' },
  HUF: { sym: 'Ft', name: 'Forint' },
  USD: { sym: '$', name: 'Dollar' },
  GBP: { sym: '£', name: 'Pound' },
  CHF: { sym: 'Fr', name: 'Franc' },
};

let currencyPickerTarget = 'from';

function openCurrencyPicker(target) {
  audio.play('tick');
  currencyPickerTarget = target;
  const current = target === 'from' ? state.fx.from : state.fx.to;
  dom.currencyPickerList.innerHTML = CURRENCIES.map((code) => {
    const info = CURRENCY_INFO[code] || { sym: code, name: code };
    const isSel = code === current;
    const rateHuf = state.rates[code] || 1;
    const rateLabel = code === 'HUF' ? 'Alap' : `${formatNumber(rateHuf, { maxDecimals: 2 })} Ft`;
    return `
      <button class="currency-option ${isSel ? 'is-selected' : ''}" data-pick-currency="${code}" type="button">
        <span class="currency-option-left">
          <span class="curr-monogram ${isSel ? 'is-accent' : ''} mono">${info.sym}</span>
          <span class="curr-meta">
            <span class="curr-code">${code}</span>
            <span class="curr-name">${info.name}</span>
          </span>
        </span>
        <span class="currency-option-rate mono">${rateLabel}</span>
      </button>
    `;
  }).join('');
  dom.currencyModal.classList.add('is-open');
  dom.currencyModal.setAttribute('aria-hidden', 'false');
}

function closeCurrencyPicker() {
  dom.currencyModal.classList.remove('is-open');
  dom.currencyModal.setAttribute('aria-hidden', 'true');
}

function renderFx() {
  const { amountStr, from, to, timeframe = '1M', feePct = 0 } = state.fx;
  const amount = parseFxAmount(amountStr);
  const fromInfo = CURRENCY_INFO[from] || { sym: from, name: from };
  const toInfo = CURRENCY_INFO[to] || { sym: to, name: to };

  dom.fxFromSym.textContent = fromInfo.sym;
  dom.fxFromCode.textContent = from;
  dom.fxFromName.textContent = fromInfo.name;
  dom.fxToSym.textContent = toInfo.sym;
  dom.fxToCode.textContent = to;
  dom.fxToName.textContent = toInfo.name;

  dom.fxFromAmount.textContent = formatFxInputDisplay(amountStr);
  if (document.activeElement !== dom.fxFeePct) {
    dom.fxFeePct.value = feePct;
  }

  dom.fxTfRow.querySelectorAll('.tf-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.tf === timeframe);
  });

  const rate = (state.rates[from] || 1) / (state.rates[to] || 1);
  const netAmount = Math.max(0, amount * (1 - (Number(feePct) || 0) / 100)) * rate;
  dom.fxToAmount.textContent = formatNumber(netAmount, { currency: to });

  renderFxChart(from, to, timeframe);
}

function handleFxKey(key) {
  let s = state.fx.amountStr || '';
  if (key === ',') {
    if (s.includes(',')) return;
    s = s ? `${s},` : '0,';
  } else if (key === '000') {
    if (!s || s === '0' || s.includes(',') || s.length + 3 > 11) return;
    s = `${s}000`;
  } else {
    if (s === '0') s = key;
    else if (s.length < 11) s = `${s}${key}`;
  }
  audio.play('digit');
  state.fx.amountStr = s;
  saveState();
  renderFx();
}

function handleFxBackspace() {
  audio.play('delete');
  state.fx.amountStr = (state.fx.amountStr || '').slice(0, -1) || '0';
  saveState();
  renderFx();
}

function handleFxClear() {
  audio.play('delete');
  state.fx.amountStr = '0';
  saveState();
  renderFx();
}

function sendFxToCalculator() {
  const { amountStr, from, to, feePct = 0 } = state.fx;
  const amount = parseFxAmount(amountStr);
  if (amount <= 0) return;

  const rate = (state.rates[from] || 1) / (state.rates[to] || 1);
  const netTarget = Math.max(0, amount * (1 - (Number(feePct) || 0) / 100)) * rate;
  const rounded = to === 'HUF' ? Math.round(netTarget) : Math.round(netTarget * 100) / 100;

  const sheet = getActiveSheet();
  sheet.lines.push({
    id: uid(),
    label: `${from}→${to}`,
    expr: String(rounded),
    currency: to,
  });
  sheet.updatedAt = Date.now();
  editingLineId = null;
  audio.play('equals');
  saveState();
  setMode('calc');
  showToast(`Beszúrva: ${formatNumber(rounded, { currency: to })}`);
}

/* ==========================================================================
   MODE 3: History & Saved Sheets
   ========================================================================== */

function formatRelativeTime(ts) {
  const diff = Date.now() - ts;
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return 'épp most';
  if (mins < 60) return `${mins} perce`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs} órája`;
  return `${Math.floor(hrs / 24)} napja`;
}

function buildSheetTextExport(sheet) {
  const evaluated = evaluateTape(sheet.lines, sheet.baseCurrency, state.rates);
  const lines = [sheet.title, '—'.repeat(24)];
  evaluated.forEach((r, i) => {
    const prefix = r.label ? `${r.label}: ` : `${String(i + 1).padStart(2, '0')}. `;
    const val = r.value !== null ? formatNumber(r.value, { currency: r.currency }) : '—';
    lines.push(`${prefix}${prettifyExpression(r.expr)} = ${val}`);
  });
  return lines.join('\n');
}

function renderHistoryList(query = '') {
  const q = query.trim().toLowerCase();
  const sorted = [...state.sheets].sort((a, b) => b.updatedAt - a.updatedAt);

  const filtered = sorted.filter((s) => {
    if (!q) return true;
    if (s.title.toLowerCase().includes(q)) return true;
    return s.lines.some(
      (l) =>
        (l.label && l.label.toLowerCase().includes(q)) ||
        (l.expr && l.expr.toLowerCase().includes(q))
    );
  });

  dom.sheetsCount.textContent = state.sheets.length;

  if (filtered.length === 0) {
    dom.historyList.innerHTML = `<div class="tape-empty">Nincs találat erre: „${escapeHtml(query)}”</div>`;
    return;
  }

  dom.historyList.innerHTML = filtered
    .map((sheet) => {
      const evaluated = evaluateTape(sheet.lines, sheet.baseCurrency, state.rates);
      const validRows = evaluated.filter((r) => r.value !== null);
      const lastRow = validRows[validRows.length - 1];
      const finalTotal = lastRow
        ? formatNumber(lastRow.value, { currency: lastRow.currency })
        : formatNumber(0, { currency: sheet.baseCurrency });

      const previewRows = evaluated.slice(0, 3);
      const previewHtml =
        previewRows.length > 0
          ? `<div class="sheet-card-preview">
              ${previewRows
                .map((r) => {
                  const left = r.label ? `${r.label} · ${prettifyExpression(r.expr)}` : prettifyExpression(r.expr);
                  const right = r.value !== null ? formatNumber(r.value, { currency: r.currency }) : '—';
                  return `<div class="sheet-preview-line mono"><span>${escapeHtml(left)}</span><span>${escapeHtml(right)}</span></div>`;
                })
                .join('')}
            </div>`
          : '';

      const isActive = sheet.id === state.activeSheetId;

      return `
        <div class="sheet-card-item ${isActive ? 'is-active' : ''}" data-open-sheet="${sheet.id}">
          <div class="sheet-card-top">
            <span class="sheet-card-name">${escapeHtml(sheet.title)}</span>
            <span class="sheet-card-total mono">${escapeHtml(finalTotal)}</span>
          </div>
          ${previewHtml}
          <div class="sheet-card-footer">
            <span class="mono">${sheet.lines.length} sor · ${formatRelativeTime(sheet.updatedAt)}</span>
            <div class="sheet-card-actions">
              <button class="card-action-btn" data-copy-sheet="${sheet.id}">Másol</button>
              <button class="card-action-btn" data-dup-sheet="${sheet.id}">Duplikál</button>
              ${state.sheets.length > 1 ? `<button class="card-action-btn danger" data-del-sheet="${sheet.id}">Töröl</button>` : ''}
            </div>
          </div>
        </div>
      `;
    })
    .join('');
}

function createNewSheet() {
  audio.play('equals');
  const newSheet = {
    id: `sheet-${uid()}`,
    title: `Lap #${state.sheets.length + 1}`,
    baseCurrency: getActiveSheet().baseCurrency || 'HUF',
    updatedAt: Date.now(),
    lines: [],
  };
  state.sheets.unshift(newSheet);
  state.activeSheetId = newSheet.id;
  editingLineId = null;
  draftLine = { label: '', expr: '', currency: null };
  saveState();
  setMode('calc');
  showToast('Új lap létrehozva');
}

/* ==========================================================================
   Settings, Themes & Live ECB Rates
   ========================================================================== */

function applyTheme(theme) {
  if (!THEMES.includes(theme)) theme = 'graphite';
  state.theme = theme;
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', getComputedStyle(document.documentElement).getPropertyValue('--bg-app').trim() || '#0E0D0C');
  dom.html.setAttribute('data-theme', theme);
  dom.themeGrid.querySelectorAll('.theme-card').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.themeChoice === theme);
  });
  saveState();
}

function applySound(mode) {
  state.sound = mode;
  audio.setMode(mode);
  dom.soundSegmented.querySelectorAll('.seg-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.sound === mode);
  });
  saveState();
}

function openSettings() {
  audio.play('tick');
  dom.rateEur.value = state.rates.EUR;
  dom.rateUsd.value = state.rates.USD;
  dom.rateGbp.value = state.rates.GBP;
  dom.rateChf.value = state.rates.CHF;
  dom.rateStatus.textContent = state.ratesUpdatedAt
    ? `Frissítve: ${state.ratesUpdatedAt}`
    : 'Alapértelmezett középárfolyamok (szerkeszthető)';
  dom.settingsModal.classList.add('is-open');
  dom.settingsModal.setAttribute('aria-hidden', 'false');
}

function closeSettings() {
  audio.play('tick');
  dom.settingsModal.classList.remove('is-open');
  dom.settingsModal.setAttribute('aria-hidden', 'true');
}

const RATE_MAX_AGE_MS = 6 * 3600 * 1000;

async function fetchLiveRates({ silent = false } = {}) {
  if (!silent) {
    audio.play('tick');
    dom.rateStatus.textContent = 'EKB árfolyamok lekérése…';
  }
  try {
    const res = await fetch('https://api.frankfurter.dev/v1/latest?from=EUR&to=HUF,USD,GBP,CHF');
    if (!res.ok) throw new Error('HTTP error');
    const data = await res.json();
    const eurHuf = data.rates.HUF;
    if (eurHuf) {
      const r4 = (n) => Math.round(n * 10000) / 10000;
      state.rates.EUR = r4(eurHuf);
      if (data.rates.USD) state.rates.USD = r4(eurHuf / data.rates.USD);
      if (data.rates.GBP) state.rates.GBP = r4(eurHuf / data.rates.GBP);
      if (data.rates.CHF) state.rates.CHF = r4(eurHuf / data.rates.CHF);
      state.ratesUpdatedAt = `EKB · ${data.date}`;
      state.ratesFetchedAt = Date.now();
      dom.rateEur.value = state.rates.EUR;
      dom.rateUsd.value = state.rates.USD;
      dom.rateGbp.value = state.rates.GBP;
      dom.rateChf.value = state.rates.CHF;
      dom.rateStatus.textContent = `Élő EKB középárfolyam (${data.date})`;
      saveState();
      renderCalc({ flashChanged: !silent });
      renderFx();
      if (!silent) showToast(`EKB árfolyamok frissítve (${data.date})`);
    }
  } catch {
    if (!silent) {
      dom.rateStatus.textContent = 'Offline — mentett árfolyamok aktívak';
      showToast('Offline — mentett árfolyam aktív');
    }
  }
}

/** Induláskor: ha nincs kézi árfolyam és a mentett 6 óránál régebbi, csendben frissít. */
function autoRefreshRates() {
  if (state.ratesUpdatedAt === 'Manuális') return;
  if (Date.now() - (state.ratesFetchedAt || 0) < RATE_MAX_AGE_MS) return;
  fetchLiveRates({ silent: true });
}

/* ==========================================================================
   Event Bindings
   ========================================================================== */

function bindEvents() {
  // Mode switcher
  dom.modeTabs.forEach((btn) => {
    btn.addEventListener('click', () => {
      audio.play('tick');
      setMode(btn.dataset.mode);
    });
  });

  // Calc keypad
  dom.keypad.addEventListener('click', (e) => {
    const btn = e.target.closest('button.key');
    if (!btn) return;
    const insert = btn.dataset.insert;
    const action = btn.dataset.action;

    if (insert !== undefined) {
      audio.play(['+', '-', '*', '/'].includes(insert) ? 'op' : 'digit');
      insertIntoExpr(insert);
      return;
    }
    if (action === 'percent') {
      audio.play('op');
      insertIntoExpr('%');
    } else if (action === 'sum-insert') {
      insertVariable('összesen');
    } else if (action === 'backspace') {
      handleCalcBackspace();
    } else if (action === 'clear') {
      handleCalcClear();
    } else if (action === 'commit') {
      handleCalcCommit();
    }
  });

  // Calc context chips
  dom.contextChips.addEventListener('click', (e) => {
    const btn = e.target.closest('button.ctx-chip');
    if (!btn) return;
    if (btn.dataset.insertVar) insertVariable(btn.dataset.insertVar);
    else if (btn.dataset.quickOp) applyQuickOp(btn.dataset.quickOp);
    else if (btn.dataset.action === 'vat-add') applyVatAdd();
    else if (btn.dataset.action === 'vat-net') applyVatNet();
  });

  // Tape click & delete
  dom.tapeList.addEventListener('click', (e) => {
    const delBtn = e.target.closest('[data-delete-line]');
    if (delBtn) {
      e.stopPropagation();
      const id = delBtn.dataset.deleteLine;
      const sheet = getActiveSheet();
      sheet.lines = sheet.lines.filter((l) => l.id !== id);
      if (editingLineId === id) editingLineId = null;
      sheet.updatedAt = Date.now();
      audio.play('delete');
      saveState();
      renderCalc({ flashChanged: true });
      return;
    }
    const row = e.target.closest('.tape-row');
    if (!row) return;
    audio.play('tick');
    editingLineId = editingLineId === row.dataset.lineId ? null : row.dataset.lineId;
    renderCalc();
  });

  dom.sheetTitleInput.addEventListener('input', () => {
    const sheet = getActiveSheet();
    sheet.title = dom.sheetTitleInput.value || 'Névtelen lap';
    sheet.updatedAt = Date.now();
    saveState();
  });

  dom.activeLabelInput.addEventListener('input', () => {
    getWorkingLine().label = dom.activeLabelInput.value;
    getActiveSheet().updatedAt = Date.now();
    saveState();
    renderCalc({ flashChanged: Boolean(editingLineId) });
  });

  dom.activeExprInput.addEventListener('input', () => setWorkingExpr(dom.activeExprInput.value));

  dom.btnLineCurrency.addEventListener('click', () => {
    audio.play('tick');
    const sheet = getActiveSheet();
    const line = getWorkingLine();
    const curr = line.currency || sheet.baseCurrency;
    line.currency = CURRENCIES[(CURRENCIES.indexOf(curr) + 1) % CURRENCIES.length];
    sheet.updatedAt = Date.now();
    saveState();
    renderCalc({ flashChanged: true });
    showToast(`Deviza: ${line.currency}`);
  });

  const copyHero = () => {
    const txt = dom.activeResultValue.textContent;
    copyText(txt, `Másolva: ${txt}`);
  };
  dom.activeResultValue.addEventListener('click', copyHero);

  // FX Mode bindings (Timeframes, Scrubbing, Fee, Swap)
  dom.fxTfRow.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-tf]');
    if (!btn) return;
    audio.play('tick');
    state.fx.timeframe = btn.dataset.tf;
    saveState();
    renderFx();
  });

  const scrubChart = (clientX) => {
    const coords = dom.fxChartSvg._coords;
    if (!coords || coords.length === 0) return;
    const rect = dom.fxChartWrap.getBoundingClientRect();
    const ratio = Math.min(1, Math.max(0, (clientX - rect.left) / rect.width));
    const idx = Math.round(ratio * (coords.length - 1));
    const pt = coords[idx];
    const decimals = state.fx.to === 'HUF' ? 2 : 4;
    dom.fxChartRate.textContent = formatNumber(pt.rate, { maxDecimals: decimals });
    dom.fxScrubDate.textContent = pt.date;
    dom.fxCrosshair.style.opacity = '1';
    dom.fxCrosshair.style.left = `${(pt.x / 320) * 100}%`;
    dom.fxDot.style.opacity = '1';
    dom.fxDot.style.left = `${(pt.x / 320) * 100}%`;
    dom.fxDot.style.top = `${(pt.y / 96) * 100}%`;
  };

  const resetScrub = () => {
    dom.fxCrosshair.style.opacity = '0';
    dom.fxDot.style.opacity = '0';
    if (currentChartPoints.length > 0) {
      const last = currentChartPoints[currentChartPoints.length - 1];
      const decimals = state.fx.to === 'HUF' ? 2 : 4;
      dom.fxChartRate.textContent = formatNumber(last.rate, { maxDecimals: decimals });
      dom.fxScrubDate.textContent = '';
    }
  };

  dom.fxChartWrap.addEventListener('pointermove', (e) => scrubChart(e.clientX));
  dom.fxChartWrap.addEventListener('pointerdown', (e) => scrubChart(e.clientX));
  dom.fxChartWrap.addEventListener('pointerleave', resetScrub);
  dom.fxChartWrap.addEventListener('pointerup', resetScrub);

  dom.fxFeePct.addEventListener('input', () => {
    state.fx.feePct = Math.max(0, parseFloat(dom.fxFeePct.value) || 0);
    saveState();
    renderFx();
  });

  dom.fxFromTrigger.addEventListener('click', () => openCurrencyPicker('from'));
  dom.fxToTrigger.addEventListener('click', () => openCurrencyPicker('to'));
  dom.btnCloseCurrency.addEventListener('click', closeCurrencyPicker);
  dom.currencyBackdrop.addEventListener('click', closeCurrencyPicker);
  dom.currencyPickerList.addEventListener('click', (e) => {
    const opt = e.target.closest('[data-pick-currency]');
    if (!opt) return;
    const picked = opt.dataset.pickCurrency;
    audio.play('tick');
    if (currencyPickerTarget === 'from') {
      if (picked === state.fx.to) state.fx.to = state.fx.from;
      state.fx.from = picked;
    } else {
      if (picked === state.fx.from) state.fx.from = state.fx.to;
      state.fx.to = picked;
    }
    saveState();
    closeCurrencyPicker();
    renderFx();
  });

  dom.fxSwapBtn.addEventListener('click', () => {
    audio.play('tick');
    dom.fxSwapBtn.classList.toggle('spin');
    pop(dom.fxToAmount);
    const tmp = state.fx.from;
    state.fx.from = state.fx.to;
    state.fx.to = tmp;
    saveState();
    renderFx();
  });

  dom.fxBtnRefresh.addEventListener('click', () => fetchLiveRates());
  dom.fxBtnSendCalc.addEventListener('click', sendFxToCalculator);

  dom.fxKeypad.addEventListener('click', (e) => {
    const btn = e.target.closest('button.key');
    if (!btn) return;
    if (btn.dataset.fxKey) handleFxKey(btn.dataset.fxKey);
    else if (btn.dataset.fxAction === 'backspace') handleFxBackspace();
    else if (btn.dataset.fxAction === 'clear') handleFxClear();
    else if (btn.dataset.fxAction === 'copy') {
      const txt = dom.fxToAmount.textContent;
      copyText(txt, `Másolva: ${txt}`);
    }
  });

  // History Mode bindings
  dom.btnNewSheet.addEventListener('click', createNewSheet);
  dom.historySearch.addEventListener('input', () => renderHistoryList(dom.historySearch.value));
  dom.historyList.addEventListener('click', (e) => {
    const copyBtn = e.target.closest('[data-copy-sheet]');
    if (copyBtn) {
      e.stopPropagation();
      const s = state.sheets.find((x) => x.id === copyBtn.dataset.copySheet);
      if (s) copyText(buildSheetTextExport(s), 'Teljes lap másolva');
      return;
    }
    const dupBtn = e.target.closest('[data-dup-sheet]');
    if (dupBtn) {
      e.stopPropagation();
      const orig = state.sheets.find((x) => x.id === dupBtn.dataset.dupSheet);
      if (orig) {
        audio.play('tick');
        state.sheets.unshift({
          id: `sheet-${uid()}`,
          title: `${orig.title} (másolat)`,
          baseCurrency: orig.baseCurrency,
          updatedAt: Date.now(),
          lines: orig.lines.map((l) => ({ ...l, id: uid() })),
        });
        saveState();
        renderHistoryList(dom.historySearch.value);
        showToast('Lap duplikálva');
      }
      return;
    }
    const delBtn = e.target.closest('[data-del-sheet]');
    if (delBtn) {
      e.stopPropagation();
      if (state.sheets.length <= 1) return;
      const id = delBtn.dataset.delSheet;
      audio.play('delete');
      state.sheets = state.sheets.filter((x) => x.id !== id);
      if (state.activeSheetId === id) {
        state.activeSheetId = state.sheets[0].id;
        editingLineId = null;
      }
      saveState();
      renderHistoryList(dom.historySearch.value);
      showToast('Lap törölve');
      return;
    }
    const card = e.target.closest('[data-open-sheet]');
    if (card) {
      audio.play('tick');
      state.activeSheetId = card.dataset.openSheet;
      editingLineId = null;
      draftLine = { label: '', expr: '', currency: null };
      saveState();
      setMode('calc');
    }
  });

  // Settings Modal bindings
  dom.btnSettings.addEventListener('click', openSettings);
  dom.btnCloseSettings.addEventListener('click', closeSettings);
  dom.settingsBackdrop.addEventListener('click', closeSettings);

  dom.themeGrid.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-theme-choice]');
    if (!btn) return;
    audio.play('tick');
    applyTheme(btn.dataset.themeChoice);
  });

  dom.soundSegmented.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-sound]');
    if (!btn) return;
    applySound(btn.dataset.sound);
    if (btn.dataset.sound !== 'off') audio.play('digit');
  });

  const onRateChange = () => {
    const eur = parseFloat(dom.rateEur.value);
    const usd = parseFloat(dom.rateUsd.value);
    const gbp = parseFloat(dom.rateGbp.value);
    const chf = parseFloat(dom.rateChf.value);
    if (eur > 0) state.rates.EUR = eur;
    if (usd > 0) state.rates.USD = usd;
    if (gbp > 0) state.rates.GBP = gbp;
    if (chf > 0) state.rates.CHF = chf;
    state.ratesUpdatedAt = 'Manuális';
    dom.rateStatus.textContent = 'Manuális árfolyam mentve';
    saveState();
    renderCalc({ flashChanged: true });
    renderFx();
  };
  [dom.rateEur, dom.rateUsd, dom.rateGbp, dom.rateChf].forEach((inp) => inp.addEventListener('change', onRateChange));
  dom.btnFetchRates.addEventListener('click', () => fetchLiveRates());

  // Desktop keyboard support (mode-aware!)
  window.addEventListener('keydown', (e) => {
    const tag = document.activeElement?.tagName;
    if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') {
      if (e.key === 'Enter' && document.activeElement === dom.activeExprInput) {
        e.preventDefault();
        handleCalcCommit();
      }
      return;
    }

    if (dom.settingsModal.classList.contains('is-open')) {
      if (e.key === 'Escape') closeSettings();
      return;
    }

    if (state.mode === 'fx') {
      if (/^[0-9]$/.test(e.key)) {
        e.preventDefault();
        handleFxKey(e.key);
      } else if (e.key === '.' || e.key === ',') {
        e.preventDefault();
        handleFxKey(',');
      } else if (e.key === 'Backspace') {
        e.preventDefault();
        handleFxBackspace();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        handleFxClear();
      }
      return;
    }

    if (state.mode === 'calc') {
      if (/^[0-9]$/.test(e.key)) {
        e.preventDefault();
        audio.play('digit');
        flashKey(`#keypad [data-insert="${e.key}"]`);
        insertIntoExpr(e.key);
      } else if (e.key === '.' || e.key === ',') {
        e.preventDefault();
        audio.play('digit');
        insertIntoExpr(',');
      } else if (['+', '-', '*', '/', '(', ')', '%', 'x', ':'].includes(e.key)) {
        e.preventDefault();
        audio.play('op');
        const k = e.key === 'x' ? '*' : e.key === ':' ? '/' : e.key;
        flashKey(`#keypad [data-insert="${k}"]`);
        insertIntoExpr(k);
      } else if (e.key === 'Enter' || e.key === '=') {
        e.preventDefault();
        handleCalcCommit();
      } else if (e.key === 'Backspace') {
        e.preventDefault();
        handleCalcBackspace();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        handleCalcClear();
      }
    }
  });
}

// Boot
applyTheme(state.theme);
applySound(state.sound);
updateClock();
setInterval(updateClock, 30000);
bindEvents();
setMode(state.mode);
autoRefreshRates();

requestAnimationFrame(moveTabIndicator);
