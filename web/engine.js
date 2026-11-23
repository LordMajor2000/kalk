/**
 * KALK — számoló, szalag és árfolyam-motor
 */

/**
 * Beépített pillanatkép (HUF / 1 egység) — valódi EKB-referencia, 2026-11-20
 * (frankfurter.dev). Csak addig él, amíg az app le nem tölti a friss árfolyamot.
 */
export const DEFAULT_RATES_DATE = '2026-11-20';
export const DEFAULT_RATES = {
  HUF: 1,
  EUR: 373.55,
  USD: 339.9,
  GBP: 446.11,
  CHF: 405.02,
};

export const CURRENCY_META = {
  HUF: { symbol: 'Ft', suffix: true, decimals: 0, label: 'HUF', name: 'Magyar forint', flag: '🇭🇺' },
  EUR: { symbol: '€', suffix: false, decimals: 2, label: 'EUR', name: 'Euró', flag: '🇪🇺' },
  USD: { symbol: '$', suffix: false, decimals: 2, label: 'USD', name: 'USA dollár', flag: '🇺🇸' },
  GBP: { symbol: '£', suffix: false, decimals: 2, label: 'GBP', name: 'Angol font', flag: '🇬🇧' },
  CHF: { symbol: 'CHF', suffix: true, decimals: 2, label: 'CHF', name: 'Svájci frank', flag: '🇨🇭' },
};

/**
 * Lebegőpontos zaj levágása (0.1 + 0.2 → 0.3): 12 értékes jegyre kerekít,
 * ami pénzösszegeknél bőven a kijelzett pontosság felett van.
 */
export function clean(n) {
  if (!Number.isFinite(n)) return n;
  return Number.parseFloat(n.toPrecision(12));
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
    return { value: clean(result), error: null };
  } catch (err) {
    return { value: null, error: err.message || 'Hiba' };
  }
}

export function convertCurrency(amount, from, to, rates = DEFAULT_RATES) {
  if (amount == null || Number.isNaN(amount)) return null;
  if (from === to) return amount;
  const fromRate = rates[from] || 1;
  const toRate = rates[to] || 1;
  return clean((amount * fromRate) / toRate);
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
