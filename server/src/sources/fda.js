// U.S. FDA "Recalls, Market Withdrawals & Safety Alerts" RSS feed (food, drugs, cosmetics, pet food, devices).
const { XMLParser } = require('fast-xml-parser');
const { fetchText, stripHtml, scrapePage, extractBarcodes, extractBestBefore } = require('../http');

const FEED = 'https://www.fda.gov/about-fda/contact-fda/stay-informed/rss-feeds/recalls/rss.xml';

function parse(xml) {
  const doc = new XMLParser({ ignoreAttributes: true, processEntities: true }).parse(xml);
  let items = doc?.rss?.channel?.item || [];
  if (!Array.isArray(items)) items = [items];
  return items.map(it => {
    const link = String(it.link || it.guid || '').trim();
    const date = new Date(String(it.pubDate || '').replace(/ E[SD]T$/, ' -0500'));
    return {
      id: 'fda:' + (link.split('/').filter(Boolean).pop() || link).slice(0, 120),
      source: 'fda',
      sourceName: 'U.S. FDA',
      region: 'US',
      country: 'USA',
      title: stripHtml(it.title),
      description: stripHtml(it.description),
      url: link,
      publishedAt: isNaN(date) ? new Date().toISOString() : date.toISOString(),
      sourceCategory: stripHtml(it.category || ''),
      defaultCategory: 'food'
    };
  });
}

async function fetchRecalls() {
  return parse(await fetchText(FEED));
}

async function enrich(r) {
  const page = await scrapePage(r.url);
  if (page.imageUrl) r.imageUrl = page.imageUrl;
  if (!r.description && page.description) r.description = page.description;
  const pageText = stripHtml(page.html);
  r.barcodes = extractBarcodes(pageText);
  r.bestBefore = extractBestBefore(pageText, true);
  r.enriched = 3;
  return r;
}

// FDA covers food, pet food, drugs/devices and cosmetics only.
function category(r) {
  const t = ` ${r.title} ${r.description} ${r.sourceCategory || ''} `.toLowerCase();
  if (/\b(dog|cat|pet|pets|animal|kibble|feline|canine)\b/.test(t)) return 'pets';
  if (/\b(cosmetic|shampoo|lotion|sunscreen|soap|toothpaste|mouthwash|deodorant)s?\b/.test(t)) return 'cosmetics';
  if (/\b(tablets?|capsules?|injection|drug|pharma\w*|syringe|device|catheter|sterility|ophthalmic|eye drops?|inhaler|ointment|insulin|medical)\b/.test(t)) return 'health';
  return 'food';
}

module.exports = { id: 'fda', category, fetchRecalls, enrich, parse };
