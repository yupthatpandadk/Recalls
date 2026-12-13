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

module.exports = { fetchText, fetchJson, stripHtml, decodeEntities, metaContent, scrapePage, mapLimit, isLogo, absolutize };
