// Small HTTP helpers: fetch with timeout, and reading og:image / og:description from a page.
const UA = 'Mozilla/5.0 (compatible; RecallsApp/1.0; +https://github.com/yupthatpandadk/Recalls)';

async function fetchText(url, { timeoutMs = 20000, headers = {} } = {}) {
  const ctrl = new AbortController();
  const t = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      signal: ctrl.signal,
      redirect: 'follow',
      headers: { 'User-Agent': UA, 'Accept-Language': 'da,en;q=0.8', ...headers }
    });
    if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
    return await res.text();
  } finally {
    clearTimeout(t);
  }
}

async function fetchJson(url, opts) {
  return JSON.parse(await fetchText(url, { ...opts, headers: { Accept: 'application/json' } }));
}

function decodeEntities(s) {
  return String(s || '')
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&nbsp;/g, ' ')
    .replace(/&aelig;/g, 'æ').replace(/&oslash;/g, 'ø').replace(/&aring;/g, 'å')
    .replace(/&AElig;/g, 'Æ').replace(/&Oslash;/g, 'Ø').replace(/&Aring;/g, 'Å')
    .replace(/&amp;/g, '&');
}

function stripHtml(s) {
  return decodeEntities(String(s || '').replace(/<br\s*\/?>/gi, '\n').replace(/<\/p>/gi, '\n').replace(/<[^>]+>/g, ''))
    .replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n\n').trim();
}

function metaContent(html, prop) {
  const re1 = new RegExp(`<meta[^>]+(?:property|name)=["']${prop}["'][^>]*content=["']([^"']+)["']`, 'i');
  const re2 = new RegExp(`<meta[^>]+content=["']([^"']+)["'][^>]*(?:property|name)=["']${prop}["']`, 'i');
  const m = html.match(re1) || html.match(re2);
  return m ? decodeEntities(m[1]).trim() : null;
}

function absolutize(url, base) {
  if (!url) return null;
  try { return new URL(url, base).toString(); } catch { return null; }
}

// Images that are only a site logo, not a picture of the product.
const LOGO_PATTERNS = [/logo/i, /favicon/i, /social-share/i, /default[-_]?share/i, /fda-social/i, /og-default/i];

function isLogo(url) {
  return !url || LOGO_PATTERNS.some(re => re.test(url));
}

/**
 * Reads a recall's web page and returns { imageUrl, description }.
 * Looks at og:image first, then the first real <img> in the main content.
 */
async function scrapePage(url) {
  const html = await fetchText(url);
  let image = absolutize(metaContent(html, 'og:image'), url);
  if (isLogo(image)) {
    image = null;
    const main = html.match(/<(main|article)[\s\S]*?<\/\1>/i)?.[0] || html;
    const imgs = [...main.matchAll(/<img[^>]+src=["']([^"']+)["']/gi)].map(m => absolutize(decodeEntities(m[1]), url));
    image = imgs.find(u => u && !isLogo(u) && !/\.svg(\?|$)/i.test(u) && !/icon|sprite|pixel|spacer/i.test(u)) || null;
  }
  const description = metaContent(html, 'og:description') || metaContent(html, 'description');
  return { imageUrl: image, description, html };
}

/** Runs async fn over items, at most `limit` at a time. */
async function mapLimit(items, limit, fn) {
  const out = new Array(items.length);
  let i = 0;
  const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (i < items.length) {
      const idx = i++;
      try { out[idx] = await fn(items[idx], idx); } catch (e) { out[idx] = undefined; }
    }
  });
  await Promise.all(workers);
  return out;
}

/** Finds EAN/UPC/GTIN numbers (8-14 digits) in free text. */
function extractBarcodes(text) {
  const out = new Set();
  const s = String(text || '');
  const re = /(?:EAN|GTIN|UPC|stregkode|barcode|varenummer)[^0-9]{0,25}((?:\d[\s-]?){7,13}\d)/gi;
  let m;
  while ((m = re.exec(s))) {
    const code = m[1].replace(/[\s-]/g, '');
    if (code.length >= 8 && code.length <= 14) out.add(code);
  }
  return [...out];
}

function splitCodes(v) {
  return String(v || '').split(/[,;\/\n]+| og | and /).map(x => x.replace(/[^0-9]/g, '')).filter(x => x.length >= 8 && x.length <= 14);
}

const DA_MONTHS = { januar: 1, februar: 2, marts: 3, april: 4, maj: 5, juni: 6, juli: 7, august: 8, september: 9, oktober: 10, november: 11, december: 12,
  jan: 1, feb: 2, mar: 3, apr: 4, jun: 6, jul: 7, aug: 8, sep: 9, sept: 9, okt: 10, nov: 11, dec: 12,
  january: 1, february: 2, march: 3, may: 5, june: 6, july: 7, october: 10 };

function fmt(d, m, y) {
  d = +d; m = +m; y = +y;
  if (y < 100) y += 2000;
  if (!(d >= 1 && d <= 31 && m >= 1 && m <= 12 && y >= 2000 && y <= 2100)) return null;
  return `${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}/${y}`;
}

/** All dates in a piece of text, as dd/mm/yyyy (US mm/dd/yyyy when `us` is true). */
function datesIn(text, us = false) {
  const out = [];
  const s = String(text || '');
  for (const m of s.matchAll(/\b(\d{1,2})[.\-\/](\d{1,2})[.\-\/](\d{4}|\d{2})\b/g)) {
    const v = us ? fmt(m[2], m[1], m[3]) : fmt(m[1], m[2], m[3]);
    if (v) out.push(v);
  }
  for (const m of s.matchAll(/\b(\d{4})-(\d{2})-(\d{2})\b/g)) {
    const v = fmt(m[3], m[2], m[1]);
    if (v) out.push(v);
  }
  for (const m of s.matchAll(/\b(\d{1,2})\.?\s+([a-zæøå]+)\.?\s+(\d{4})\b/gi)) {
    const mo = DA_MONTHS[m[2].toLowerCase()];
    const v = mo && fmt(m[1], mo, m[3]);
    if (v) out.push(v);
  }
  for (const m of s.matchAll(/\b([a-z]+)\.?\s+(\d{1,2}),?\s+(\d{4})\b/gi)) { // "March 14, 2028"
    const mo = DA_MONTHS[m[1].toLowerCase()];
    const v = mo && fmt(m[2], mo, m[3]);
    if (v) out.push(v);
  }
  return out;
}

const BB_LABEL = /(bedst\s*før|mindst\s+holdbar|sidste\s+anvendelses?dato|holdbarhedsdato|anvendes\s+inden|best\s*before|best\s*by|use\s*by|BBD|expiration|exp\.?\s*date|sell\s*by)/gi;

/** Best-before / use-by dates mentioned after a label, as dd/mm/yyyy, unique and in order. */
function extractBestBefore(text, us = false) {
  const s = String(text || '');
  const out = [];
  for (const m of s.matchAll(BB_LABEL)) {
    // read until the next label or at most 160 characters
    let window = s.slice(m.index + m[0].length, m.index + m[0].length + 160);
    const next = window.search(/\n\s*\n|batch|lot\b|parti|stregkode|EAN|nettovægt|net\s*w/i);
    if (next > 0) window = window.slice(0, next);
    for (const d of datesIn(window, us)) if (!out.includes(d)) out.push(d);
  }
  return out.slice(0, 12);
}

/** The article part of a page: <main>/<article>, else from the first <h1> to the footer. */
function contentHtml(html) {
  const m = html.match(/<main[\s\S]*?<\/main>/i)?.[0] || html.match(/<article[\s\S]*?<\/article>/i)?.[0];
  if (m) return m;
  const start = html.search(/<h1[\s>]/i);
  let part = start >= 0 ? html.slice(start) : (html.match(/<body[\s\S]*$/i)?.[0] || html);
  const end = part.search(/<footer[\s>]/i);
  if (end > 0) part = part.slice(0, end);
  return part;
}

const FACT_LABELS = [
  ['Stregkode', /^(?:ean[- ]?(?:nummer|kode|stregkode)?|stregkode(?:nummer)?|gtin|upc|barcode)\b/i],
  ['Bedst før', /^(?:bedst\s*før(?:\s*dato)?|mindst\s+holdbar\s+til|best\s*before|best\s*by)\b/i],
  ['Sidste anvendelsesdato', /^(?:sidste\s+anvendelses?dato|anvendes\s+inden|use\s*by)\b/i],
  ['Lot / batch', /^(?:lot(?:nummer|nr\.?)?|batch(?:nummer|nr\.?)?|partinummer|parti|chipkoder?|produktionskode|lot\s*code)\b/i],
  ['Vægt', /^(?:nettovægt|nettoindhold|vægt|net\s*w(?:eigh)?t|indhold)\b/i],
  ['Model', /^(?:model(?:nummer)?|type)\b/i],
  ['Produktionsdato', /^(?:produktionsdato|pakkedato|pakket\s+den)\b/i],
  ['Oprindelsesland', /^(?:oprindelsesland|country\s+of\s+origin)\b/i]
];

/** Pulls label/value lines like "Stregkode: 5701246046337" or "Nettovægt 450 g" out of text. */
function extractFacts(text) {
  const facts = [];
  for (const raw of String(text || '').split(/\n+/)) {
    const line = raw.trim();
    if (!line || line.length > 220) continue;
    for (const [label, re] of FACT_LABELS) {
      const m = line.match(re);
      if (!m) continue;
      const value = line.slice(m[0].length).replace(/^[\s:.\-–]+/, '').trim();
      if (!value || value.length > 180) break;
      const old = facts.find(f => f.label === label);
      if (old) { if (!old.value.includes(value)) old.value += ', ' + value; }
      else facts.push({ label, value });
      break;
    }
  }
  return facts.slice(0, 10);
}

/** Splits an article into [{title, text}] by its h2/h3 headings. */
function sectionsFromHtml(html, skip = /kontakt|relaterede|del\s+siden|læs\s+også|nyhedsbrev|abonn|cookie|footer|menu/i) {
  const cleaned = contentHtml(html).replace(/<(script|style|nav|form|aside|figure)[\s\S]*?<\/\1>/gi, '');
  const parts = cleaned.split(/<h[23][^>]*>/i).slice(1);
  const out = [];
  for (const part of parts) {
    const end = part.search(/<\/h[23]>/i);
    if (end < 0) continue;
    const title = stripHtml(part.slice(0, end));
    const text = stripHtml(part.slice(end).replace(/<\/h[23]>/i, ''));
    if (!title || !text || skip.test(title) || text.length < 2) continue;
    out.push({ title, text: text.slice(0, 1500) });
    if (out.length >= 8) break;
  }
  return out;
}

module.exports = { contentHtml, extractFacts, datesIn, extractBestBefore, sectionsFromHtml, extractBarcodes, splitCodes, fetchText, fetchJson, stripHtml, decodeEntities, metaContent, scrapePage, mapLimit, isLogo, absolutize };
