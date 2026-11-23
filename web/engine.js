/**
 * KALK — Calculation, Live Tape & Revolut Exchange Engine
 */

export const DEFAULT_RATES = {
  HUF: 1,
  EUR: 405.0,
  USD: 375.0,
  GBP: 482.0,
  CHF: 432.0,
};

export const CURRENCY_META = {
  HUF: { symbol: 'Ft', suffix: true, decimals: 0, label: 'HUF', name: 'Magyar forint', flag: '🇭🇺' },
  EUR: { symbol: '€', suffix: false, decimals: 2, label: 'EUR', name: 'Euró', flag: '🇪🇺' },
  USD: { symbol: '$', suffix: false, decimals: 2, label: 'USD', name: 'USA dollár', flag: '🇺🇸' },
  GBP: { symbol: '£', suffix: false, decimals: 2, label: 'GBP', name: 'Angol font', flag: '🇬🇧' },
  CHF: { symbol: 'CHF', suffix: true, decimals: 2, label: 'CHF', name: 'Svájci frank', flag: '🇨🇭' },
};

/**
 * Revolut Hungary Fee Schedule (2026)
 * - Standard: 350,000 Ft/mo free weekday limit, 1% fair usage over limit, 1% weekend markup
 * - Plus: 1,050,000 Ft/mo free weekday limit, 0.5% fair usage over limit, 0.5% weekend markup
 * - Premium / Metal / Ultra: Unlimited weekday, 0% fair usage, 0% weekend markup
 */
export const REVOLUT_PLANS = {
  standard: {
    id: 'standard',
    name: 'Standard',
    monthlyLimitHuf: 350_000,
    overLimitFeePct: 1.0,
    weekendFeePct: 1.0,
    note: '350e Ft/hó limit · felette 1% · hétvége +1%',
  },
  plus: {
    id: 'plus',
    name: 'Plus',
    monthlyLimitHuf: 1_050_000,
    overLimitFeePct: 0.5,
    weekendFeePct: 0.5,
    note: '1,05M Ft/hó limit · felette 0,5% · hétvége +0,5%',
  },
  premium: {
    id: 'premium',
    name: 'Premium+',
    monthlyLimitHuf: Infinity,
    overLimitFeePct: 0,
    weekendFeePct: 0,
    note: 'Premium / Metal / Ultra · 0% díj, korlátlan',
  },
};

/**
 * Calculate exact Revolut exchange output including fair-usage limit and weekend markup.
 */
export function calculateRevolutExchange({
  amount,
  from,
  to,
  planId = 'standard',
  isWeekend = false,
  alreadyOverLimit = false,
  rates = DEFAULT_RATES,
}) {
  const plan = REVOLUT_PLANS[planId] || REVOLUT_PLANS.standard;
  const safeAmount = Math.max(0, Number(amount) || 0);

  if (from === to || safeAmount === 0) {
    return {
      midRate: 1,
      effectiveRate: 1,
      grossTarget: safeAmount,
      netTarget: safeAmount,
      weekendFeeFrom: 0,
      overLimitFeeFrom: 0,
      totalFeeFrom: 0,
      totalFeeHuf: 0,
      totalFeePct: 0,
      excessHuf: 0,
      plan,
    };
  }

  const fromRateHuf = rates[from] || 1;
  const toRateHuf = rates[to] || 1;
  const midRate = fromRateHuf / toRateHuf; // 1 FROM = midRate TO
  const amountInHuf = safeAmount * fromRateHuf;

  // Weekend markup applies to the whole amount
  const weekendFeePct = isWeekend ? plan.weekendFeePct : 0;
  const weekendFeeFrom = safeAmount * (weekendFeePct / 100);

  // Fair usage limit fee applies to the portion exceeding the monthly limit
  let overLimitFeeFrom = 0;
  let excessHuf = 0;
  if (plan.overLimitFeePct > 0 && Number.isFinite(plan.monthlyLimitHuf)) {
    if (alreadyOverLimit) {
      excessHuf = amountInHuf;
      overLimitFeeFrom = safeAmount * (plan.overLimitFeePct / 100);
    } else if (amountInHuf > plan.monthlyLimitHuf) {
      excessHuf = amountInHuf - plan.monthlyLimitHuf;
      const excessFrom = excessHuf / fromRateHuf;
      overLimitFeeFrom = excessFrom * (plan.overLimitFeePct / 100);
    }
  }

  const totalFeeFrom = weekendFeeFrom + overLimitFeeFrom;
  const totalFeeHuf = totalFeeFrom * fromRateHuf;
  const totalFeePct = safeAmount > 0 ? (totalFeeFrom / safeAmount) * 100 : 0;

  const grossTarget = safeAmount * midRate;
  const netFrom = Math.max(0, safeAmount - totalFeeFrom);
  const netTarget = netFrom * midRate;
  const effectiveRate = safeAmount > 0 ? netTarget / safeAmount : midRate;

  return {
    midRate,
    effectiveRate,
    grossTarget,
    netTarget,
    weekendFeeFrom,
    overLimitFeeFrom,
    totalFeeFrom,
    totalFeeHuf,
    totalFeePct,
    excessHuf,
    plan,
  };
}

/**
 * Normalize a label into a valid variable identifier.
 */
export function normalizeVarName(label) {
  if (!label) return '';
  return label
    .trim()
    .toLowerCase()
    .replace(/\s+/g, '_')
    .replace(/[^\p{L}\p{N}_]/gu, '');
}

function tokenize(expr) {
  const tokens = [];
  const s = expr
    .replace(/×/g, '*')
    .replace(/÷/g, '/')
    .replace(/−/g, '-')
    .replace(/,/g, '.');

  let i = 0;
  while (i < s.length) {
    const ch = s[i];
    if (/\s/.test(ch)) {
      i++;
      continue;
    }

    if (/[0-9.]/.test(ch)) {
      let numStr = '';
      let hasDot = false;
      while (i < s.length) {
        if (/[0-9]/.test(s[i])) {
          numStr += s[i++];
        } else if (s[i] === '.' && !hasDot) {
          hasDot = true;
          numStr += s[i++];
        } else if (
          s[i] === ' ' &&
          !hasDot &&
          /^\s[0-9]{3}(?![0-9])/.test(s.slice(i))
        ) {
          i++;
        } else {
          break;
        }
      }
      const val = parseFloat(numStr);
      if (Number.isNaN(val)) throw new Error('Érvénytelen szám');
      tokens.push({ type: 'NUMBER', value: val });
      continue;
    }

    if ('+-*/^()%'.includes(ch)) {
      tokens.push({ type: 'OP', value: ch });
      i++;
      continue;
    }

    if (/[\p{L}_]/u.test(ch)) {
      let id = '';
      while (i < s.length && /[\p{L}\p{N}_]/u.test(s[i])) {
        id += s[i++];
      }
      tokens.push({ type: 'IDENT', value: id.toLowerCase() });
      continue;
    }

    if ('€$£'.includes(ch)) {
      i++;
      continue;
    }

    throw new Error(`Ismeretlen karakter: ${ch}`);
  }

  return tokens;
}

export function evaluateExpression(expr, context = {}) {
  const trimmed = (expr || '').trim();
  if (!trimmed) return { value: null, error: null };

  try {
    const tokens = tokenize(trimmed);
    if (tokens.length === 0) return { value: null, error: null };

    let pos = 0;
    const peek = () => tokens[pos] || null;
    const consume = () => tokens[pos++];

    function parseAddSub() {
      let left = parseMulDiv();
      while (peek() && peek().type === 'OP' && (peek().value === '+' || peek().value === '-')) {
        const op = consume().value;
        const rightInfo = parseMulDivWithPercent();
        let right = rightInfo.value;
        if (rightInfo.isPercent) {
          right = left * (right / 100);
        }
        left = op === '+' ? left + right : left - right;
      }
      return left;
    }

    function parseMulDivWithPercent() {
      let left = parsePower();
      let isPercent = false;

      if (peek() && peek().type === 'OP' && peek().value === '%') {
        consume();
        isPercent = true;
      }

      if (!isPercent) {
        while (peek() && peek().type === 'OP' && (peek().value === '*' || peek().value === '/')) {
          const op = consume().value;
          let right = parsePower();
          if (peek() && peek().type === 'OP' && peek().value === '%') {
            consume();
            right = right / 100;
          }
          if (op === '/') {
            if (right === 0) throw new Error('Nullával való osztás');
            left = left / right;
          } else {
            left = left * right;
          }
        }
      }

      return { value: left, isPercent };
    }

    function parseMulDiv() {
      let left = parsePower();
      if (peek() && peek().type === 'OP' && peek().value === '%') {
        consume();
        left = left / 100;
      }
      while (peek() && peek().type === 'OP' && (peek().value === '*' || peek().value === '/')) {
        const op = consume().value;
        let right = parsePower();
        if (peek() && peek().type === 'OP' && peek().value === '%') {
          consume();
          right = right / 100;
        }
        if (op === '/') {
          if (right === 0) throw new Error('Nullával való osztás');
          left = left / right;
        } else {
          left = left * right;
        }
      }
      return left;
    }

    function parsePower() {
      let base = parseUnary();
      if (peek() && peek().type === 'OP' && peek().value === '^') {
        consume();
        const exp = parsePower();
        return Math.pow(base, exp);
      }
      return base;
    }

    function parseUnary() {
      if (peek() && peek().type === 'OP' && (peek().value === '+' || peek().value === '-')) {
        const op = consume().value;
        const val = parseUnary();
        return op === '-' ? -val : val;
      }
      return parsePrimary();
    }

    function parsePrimary() {
      const tok = peek();
      if (!tok) throw new Error('Hiányos képlet');

      if (tok.type === 'NUMBER') {
        consume();
        return tok.value;
      }

      if (tok.type === 'IDENT') {
        consume();
        const key = tok.value;
        if (Object.prototype.hasOwnProperty.call(context, key)) {
          return context[key];
        }
        if (key === 'pi') return Math.PI;
        if (key === 'e') return Math.E;
        throw new Error(`Ismeretlen: ${key}`);
      }

      if (tok.type === 'OP' && tok.value === '(') {
        consume();
        const val = parseAddSub();
        if (!peek() || peek().type !== 'OP' || peek().value !== ')') {
          return val;
        }
        consume();
        return val;
      }

      throw new Error('Hibás kifejezés');
    }

    const result = parseAddSub();
    if (peek()) return { value: null, error: 'incomplete' };
    if (!Number.isFinite(result)) return { value: null, error: 'Túlcsordulás' };
    return { value: result, error: null };
  } catch (err) {
    return { value: null, error: err.message || 'Hiba' };
  }
}

export function convertCurrency(amount, from, to, rates = DEFAULT_RATES) {
  if (amount == null || Number.isNaN(amount)) return null;
  if (from === to) return amount;
  const fromRate = rates[from] || 1;
  const toRate = rates[to] || 1;
  return (amount * fromRate) / toRate;
}

export function evaluateTape(lines, baseCurrency = 'HUF', rates = DEFAULT_RATES) {
  const results = [];
  const namedValues = {};
  const lineValues = [];
  let lastValid = null;

  for (let idx = 0; idx < lines.length; idx++) {
    const line = lines[idx];
    const lineCurrency = line.currency || baseCurrency;
    const ctx = {};

    let runningSum = 0;
    for (const prevRes of results) {
      if (prevRes.value !== null && !prevRes.isAggregate) {
        runningSum += convertCurrency(prevRes.value, prevRes.currency, lineCurrency, rates);
      }
    }
    ctx.sum = runningSum;
    ctx.osszesen = runningSum;
    ctx['összesen'] = runningSum;

    lineValues.forEach((info, i) => {
      if (info) {
        ctx[`s${i + 1}`] = convertCurrency(info.value, info.currency, lineCurrency, rates);
      }
    });

    if (lastValid) {
      const prevConv = convertCurrency(lastValid.value, lastValid.currency, lineCurrency, rates);
      ctx.prev = prevConv;
      ctx.elozo = prevConv;
      ctx['előző'] = prevConv;
    }

    for (const [k, info] of Object.entries(namedValues)) {
      ctx[k] = convertCurrency(info.value, info.currency, lineCurrency, rates);
    }

    const exprLower = (line.expr || '').toLowerCase();
    const isAggregate = /\b(sum|osszesen|összesen)\b/u.test(exprLower);

    const { value, error } = evaluateExpression(line.expr, ctx);
    const varName = normalizeVarName(line.label);

    const evaluated = {
      ...line,
      currency: lineCurrency,
      value,
      error,
      varName,
      isAggregate,
    };

    results.push(evaluated);

    if (value !== null) {
      const info = { value, currency: lineCurrency };
      lastValid = info;
      lineValues[idx] = info;
      if (varName) namedValues[varName] = info;
    } else {
      lineValues[idx] = null;
    }
  }

  return results;
}

export function formatNumber(value, options = {}) {
  if (value === null || value === undefined || Number.isNaN(value)) return '—';
  const { currency = null, maxDecimals = 2, compact = false } = options;

  let decimals = maxDecimals;
  if (currency && CURRENCY_META[currency]) {
    decimals = CURRENCY_META[currency].decimals;
    if (currency === 'HUF' && Math.abs(value) < 100 && Math.abs(value % 1) > 0.005) {
      decimals = 2;
    }
  }

  const rounded = Math.round(value * Math.pow(10, decimals)) / Math.pow(10, decimals);
  const abs = Math.abs(rounded);

  let str;
  if (compact && abs >= 1_000_000_000) {
    str = (rounded / 1_000_000_000).toFixed(2).replace('.', ',') + ' Mrd';
  } else {
    const fixed = Number.isInteger(rounded) && (!currency || currency === 'HUF')
      ? Math.round(rounded).toString()
      : rounded.toFixed(decimals).replace(/\.?0+$/, '');

    const [intPart, decPart] = fixed.split('.');
    const formattedInt = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, '\u202F');
    str = decPart !== undefined ? `${formattedInt},${decPart}` : formattedInt;
  }

  if (currency && CURRENCY_META[currency]) {
    const meta = CURRENCY_META[currency];
    return meta.suffix ? `${str} ${meta.symbol}` : `${meta.symbol}${str}`;
  }

  return str;
}

export function prettifyExpression(expr) {
  if (!expr) return '';
  return expr
    .replace(/\*/g, ' × ')
    .replace(/\//g, ' ÷ ')
    .replace(/\+/g, ' + ')
    .replace(/(?<=\S)-(?=\S)/g, ' − ')
    .replace(/\s+/g, ' ')
    .trim();
}
