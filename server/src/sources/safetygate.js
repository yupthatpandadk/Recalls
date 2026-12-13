// EU Safety Gate (formerly RAPEX): weekly report XML export.
// List:   /api/download/weeklyReport/list/xml/en  -> <weeklyReport><reference/><publicationDate/><URL/></weeklyReport>
// Detail: the <URL> of a report -> many <notifications> entries with <pictures><picture/></pictures>
const { XMLParser } = require('fast-xml-parser');
const { fetchText, decodeEntities, splitCodes, extractBestBefore } = require('../http');

const LIST = 'https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/list/xml/en';
const REPORTS_TO_READ = 3; // latest weekly reports

const parser = new XMLParser({ ignoreAttributes: false, attributeNamePrefix: '@', processEntities: true, parseTagValue: false });

function text(v) {
  if (v == null) return '';
  if (typeof v === 'object') {
    if (v['@xsi:nil'] === 'true') return '';
    return text(v['#text']);
  }
  return decodeEntities(String(v)).trim();
}

function asArray(v) { return v == null ? [] : Array.isArray(v) ? v : [v]; }

/** Finds every value stored under `key` anywhere in the parsed document. */
function findAll(node, key, out = []) {
  if (!node || typeof node !== 'object') return out;
  for (const [k, v] of Object.entries(node)) {
    if (k === key) out.push(...asArray(v));
    else if (typeof v === 'object') asArray(v).forEach(x => findAll(x, key, out));
  }
  return out;
}

function parseList(xml) {
  const reports = findAll(parser.parse(xml), 'weeklyReport');
  return reports.map(r => ({ reference: text(r.reference), date: text(r.publicationDate), url: text(r.URL) }))
    .filter(r => r.url);
}

function parseDate(ddmmyyyy) {
  const m = /^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$/.exec(ddmmyyyy || '');
  if (!m) return null;
  return new Date(Date.UTC(+m[3], +m[2] - 1, +m[1], 12)).toISOString();
}

function parseReport(xml) {
  const notes = findAll(parser.parse(xml), 'notifications');
  return notes.map(n => {
    const caseNumber = text(n.caseNumber);
    const product = text(n.product);
    const brand = text(n.brand);
    const name = text(n.name);
    const pictures = findAll(n.pictures, 'picture').map(text).filter(Boolean);
    const unknown = v => !v || /^unknown$/i.test(v);
    const titleParts = [unknown(brand) ? '' : brand, unknown(name) ? '' : name].filter(Boolean).join(' ');
    const title = titleParts ? `${product}: ${titleParts}` : product || caseNumber;
    const desc = text(n.description);
    const danger = text(n.danger);
    const country = text(n.notifyingCountry);
    return {
      id: 'eu:' + caseNumber.replace(/[^A-Za-z0-9]+/g, '-'),
      source: 'safetygate',
      sourceName: 'EU Safety Gate',
      region: /^denmark$/i.test(country) ? 'DK' : 'EU',
      country,
      barcodes: splitCodes(text(n.barcode)),
      bestBefore: extractBestBefore(`${text(n.batchNumber)}\n${text(n.productionDates)}`),
      serious: /serious/i.test(text(n.level)),
      title,
      brand: unknown(brand) ? null : brand,
      description: [desc, danger].filter(Boolean).join('\n\n'),
      hazard: [text(n.riskType), text(n.level)].filter(Boolean).join(' – ') || null,
      details: [
        danger && `Fare: ${danger}`,
        text(n.measures) && `Tiltag: ${text(n.measures)}`,
        text(n.type_numberOfModel) && `Model: ${text(n.type_numberOfModel)}`,
        text(n.batchNumber) && `Batch: ${text(n.batchNumber)}`,
        text(n.barcode) && `Stregkode: ${text(n.barcode)}`,
        text(n.productionDates) && `Datoer: ${text(n.productionDates)}`,
        country && `Anmeldt af: ${country}`,
        text(n.countryOfOrigin) && `Oprindelsesland: ${text(n.countryOfOrigin)}`
      ].filter(Boolean).join('\n'),
      imageUrl: pictures[0] || null,
      images: pictures,
      url: text(n.reference) || text(n.URLrecall) || 'https://ec.europa.eu/safety-gate-alerts/',
      publishedAt: parseDate(text(n.publicationDate)) || new Date().toISOString(),
      sourceCategory: text(n.category)
    };
  }).filter(r => r.id !== 'eu:');
}

async function fetchRecalls() {
  const reports = parseList(await fetchText(LIST)).slice(0, REPORTS_TO_READ);
  const all = [];
  for (const rep of reports) {
    try { all.push(...parseReport(await fetchText(rep.url, { timeoutMs: 60000 }))); }
    catch (e) { console.warn('[safetygate] report failed', rep.reference, e.message); }
  }
  return all;
}

module.exports = { id: 'safetygate', fetchRecalls, parseList, parseReport };
