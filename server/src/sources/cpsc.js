// U.S. Consumer Product Safety Commission recalls API (saferproducts.gov), JSON, includes photos.
const { fetchJson, stripHtml } = require('../http');

const API = 'https://www.saferproducts.gov/RestWebServices/Recall';
const DAYS_BACK = 60;

function names(list, key = 'Name') {
  return (list || []).map(x => (x && x[key]) || '').filter(Boolean);
}

function parse(json) {
  return (Array.isArray(json) ? json : []).map(r => {
    const images = names(r.Images, 'URL');
    const hazards = names(r.Hazards);
    const products = names(r.Products);
    const remedies = names(r.Remedies);
    const date = new Date(r.RecallDate || r.LastPublishDate);
    return {
      id: 'cpsc:' + (r.RecallNumber || r.RecallID),
      source: 'cpsc',
      sourceName: 'U.S. CPSC',
      region: 'US',
      barcodes: (r.ProductUPCs || []).map(u => String(u.UPC || '').replace(/[^0-9]/g, '')).filter(x => x.length >= 8),
      country: 'USA',
      title: stripHtml(r.Title || products[0] || 'Recall'),
      brand: names(r.Manufacturers)[0] || null,
      description: stripHtml(r.Description || ''),
      hazard: hazards.join('; ') || null,
      details: [
        hazards.length && `Hazard: ${hazards.join('; ')}`,
        remedies.length && `Remedy: ${remedies.join('; ')}`,
        r.ConsumerContact && `Contact: ${stripHtml(r.ConsumerContact)}`
      ].filter(Boolean).join('\n'),
      imageUrl: images[0] || null,
      images,
      url: r.URL || 'https://www.cpsc.gov/Recalls',
      publishedAt: isNaN(date) ? new Date().toISOString() : date.toISOString(),
      sourceCategory: [products.join(' '), (r.Products || []).map(p => p.Type || '').join(' ')].join(' ')
    };
  });
}

async function fetchRecalls() {
  const start = new Date(Date.now() - DAYS_BACK * 86400000).toISOString().slice(0, 10);
  return parse(await fetchJson(`${API}?format=json&RecallDateStart=${start}`, { timeoutMs: 60000 }));
}

module.exports = { id: 'cpsc', fetchRecalls, parse };
