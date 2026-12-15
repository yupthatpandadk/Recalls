// Runs every source, categorizes the results, fetches images for new recalls and saves them.
const { categorize } = require('./categories');
const { mapLimit, extractFacts } = require('./http');

const SOURCES = [
  require('./sources/fvst'),
  require('./sources/safetygate'),
  require('./sources/cpsc'),
  require('./sources/fda')
];

const MAX_AGE_DAYS = 120;

async function runSource(src, store) {
  const started = Date.now();
  let list = await src.fetchRecalls();
  const cutoff = new Date(Date.now() - MAX_AGE_DAYS * 86400000).toISOString();
  list = list.filter(r => r.id && r.title && r.publishedAt >= cutoff);

  // Only new recalls need their web page read (for image / full text).
  if (src.enrich) {
    const fresh = list.filter(r => !store.has(r.id) || !store.get(r.id).imageUrl || (store.get(r.id).enriched || 0) < 3);
    await mapLimit(fresh.slice(0, 40), 3, r => src.enrich(r).catch(e => console.warn(`[${src.id}] enrich ${r.url}: ${e.message}`)));
  }

  for (const r of list) {
    r.category = src.category ? src.category(r) : categorize(r, r.defaultCategory || 'other');
    delete r.defaultCategory;
    if (!r.facts && r.details) r.facts = extractFacts(r.details);
    if (r.facts && r.bestBefore?.length) {
      r.facts = r.facts.filter(f => f.label !== 'Bedst før');
      r.facts.unshift({ label: 'Bedst før', value: r.bestBefore.join(', ') });
    }
    r.images = r.images?.length ? r.images : (r.imageUrl ? [r.imageUrl] : []);
  }
  const added = store.upsert(list);
  store.meta.sources[src.id] = { ok: true, at: new Date().toISOString(), count: list.length, added: added.length, ms: Date.now() - started };
  return added;
}

async function collect(store) {
  const added = [];
  for (const src of SOURCES) {
    try {
      added.push(...await runSource(src, store));
    } catch (e) {
      console.warn(`[${src.id}] failed: ${e.message}`);
      store.meta.sources[src.id] = { ...(store.meta.sources[src.id] || {}), ok: false, error: e.message, at: new Date().toISOString() };
    }
  }
  store.meta.lastRun = new Date().toISOString();
  store.save();
  return added;
}

module.exports = { collect, SOURCES };
