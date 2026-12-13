// Recalls server: collects recalls on a timer and serves them to the app.
const path = require('path');
const express = require('express');
const { Store } = require('./store');
const { collect } = require('./collector');
const { CATEGORIES, IDS } = require('./categories');

const PORT = Number(process.env.PORT || process.env.SERVER_PORT || 3000);
const INTERVAL_MIN = Number(process.env.REFRESH_MINUTES || 30);
const ADMIN_TOKEN = process.env.ADMIN_TOKEN || '';
const store = new Store(process.env.DATA_FILE || path.join(__dirname, '..', 'data', 'recalls.json'));

const REGIONS = [
  { id: 'DK', name: 'Danmark' },
  { id: 'EU', name: 'EU' },
  { id: 'US', name: 'USA' }
];

const app = express();
app.disable('x-powered-by');
app.use((req, res, next) => { res.set('Access-Control-Allow-Origin', '*'); next(); });

const list = v => String(v || '').split(',').map(s => s.trim()).filter(Boolean);

app.get('/health', (req, res) => res.json({ ok: true, count: store.items.size, ...store.meta }));

app.get('/api/categories', (req, res) => {
  const counts = {};
  for (const r of store.items.values()) counts[r.category] = (counts[r.category] || 0) + 1;
  res.json({
    categories: CATEGORIES.map(({ id, name, icon }) => ({ id, name, icon, count: counts[id] || 0 })),
    regions: REGIONS
  });
});

app.get('/api/recalls', (req, res) => {
  const items = store.query({
    categories: list(req.query.category).filter(c => IDS.includes(c)),
    regions: list(req.query.region),
    since: req.query.since,
    before: req.query.before,
    q: req.query.q,
    limit: Number(req.query.limit) || 30,
    offset: Number(req.query.offset) || 0
  });
  res.json({ items, lastRun: store.meta.lastRun });
});

app.get('/api/barcode/:code', (req, res) => {
  res.json({ code: req.params.code, items: store.byBarcode(req.params.code).slice(0, 20) });
});

app.get('/api/recalls/:id', (req, res) => {
  const r = store.get(req.params.id);
  if (!r) return res.status(404).json({ error: 'not found' });
  res.json(r);
});

let running = false;
async function refresh() {
  if (running) return [];
  running = true;
  try {
    const added = await collect(store);
    console.log(`[collect] ${new Date().toISOString()} +${added.length} new, ${store.items.size} total`);
    return added;
  } finally { running = false; }
}

app.post('/api/refresh', async (req, res) => {
  if (!ADMIN_TOKEN || req.get('authorization') !== `Bearer ${ADMIN_TOKEN}`) return res.status(401).json({ error: 'unauthorized' });
  const added = await refresh();
  res.json({ added: added.length, total: store.items.size });
});

function start() {
  return app.listen(PORT, '0.0.0.0', () => {
    console.log(`Recalls server on port ${PORT}, refreshing every ${INTERVAL_MIN} min`);
    refresh();
    setInterval(refresh, INTERVAL_MIN * 60000);
  });
}

if (require.main === module) start();

module.exports = { app, store, refresh, start };
