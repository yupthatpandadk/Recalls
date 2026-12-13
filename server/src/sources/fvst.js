// Fødevarestyrelsen (Danish Veterinary and Food Administration): "Tilbagekaldte fødevarer" RSS feed.
const { XMLParser } = require('fast-xml-parser');
const { fetchText, stripHtml, scrapePage, extractBarcodes, extractBestBefore, sectionsFromHtml } = require('../http');

const FEED = 'https://foedevarestyrelsen.dk/handlers/DynamicRss.ashx?id=8c2cdc12-6a58-43d1-8b4e-97aa96dedd0c';

function parse(xml) {
  const doc = new XMLParser({ ignoreAttributes: true, processEntities: true }).parse(xml);
  let items = doc?.rss?.channel?.item || [];
  if (!Array.isArray(items)) items = [items];
  return items.map(it => {
    const link = String(it.link || it.guid || '').trim();
    const date = new Date(it.pubDate);
    return {
      id: 'fvst:' + (link.split('/').filter(Boolean).pop() || link),
      source: 'fvst',
      sourceName: 'Fødevarestyrelsen',
      region: 'DK',
      country: 'Danmark',
      title: stripHtml(it.title),
      description: stripHtml(it.description).replace(/\.\.$/, '…'),
      url: link,
      publishedAt: isNaN(date) ? new Date().toISOString() : date.toISOString(),
      defaultCategory: 'food'
    };
  });
}

/** Pulls the article body text from a Fødevarestyrelsen recall page. */
function articleText(html) {
  const main = html.match(/<main[\s\S]*?<\/main>/i)?.[0] || html.match(/<article[\s\S]*?<\/article>/i)?.[0];
  if (!main) return null;
  const cleaned = main.replace(/<(script|style|nav|header|footer|form)[\s\S]*?<\/\1>/gi, '');
  const text = stripHtml(cleaned);
  return text.length > 40 ? text.slice(0, 4000) : null;
}

async function fetchRecalls() {
  return parse(await fetchText(FEED));
}

// Called only for recalls we have not seen before.
async function enrich(r) {
  const page = await scrapePage(r.url);
  if (page.imageUrl) r.imageUrl = page.imageUrl;
  const body = articleText(page.html);
  if (body) {
    r.details = body;
    r.barcodes = extractBarcodes(body);
    r.bestBefore = extractBestBefore(body);
  }
  const sections = sectionsFromHtml(page.html);
  if (sections.length) {
    r.sections = sections;
    const sold = sections.find(s => /hvor\s+er|solgt|forhandl/i.test(s.title));
    if (sold) r.soldAt = sold.text.slice(0, 300);
    const why = sections.find(s => /hvorfor|årsag/i.test(s.title));
    if (why) r.hazard = why.text.split('\n')[0].slice(0, 200);
  }
  r.enriched = 2;
  if (page.description && (!r.description || r.description.endsWith('…'))) r.description = page.description;
  return r;
}

module.exports = { id: 'fvst', fetchRecalls, enrich, parse, articleText };
