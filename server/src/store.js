// Keeps recalls in memory and saves them to a JSON file (no database needed).
const fs = require('fs');
const path = require('path');

const MAX_ITEMS = 5000;

class Store {
  constructor(file) {
    this.file = file;
    this.items = new Map();
    this.meta = { lastRun: null, sources: {} };
    try {
      const data = JSON.parse(fs.readFileSync(file, 'utf8'));
      for (const r of data.items || []) this.items.set(r.id, r);
      this.meta = data.meta || this.meta;
    } catch { /* first start */ }
  }

  has(id) { return this.items.has(id); }
  get(id) { return this.items.get(id) || null; }

  /** Adds new recalls, updates known ones (keeping firstSeenAt). Returns the new ones. */
  upsert(list) {
    const added = [];
    const now = new Date().toISOString();
    for (const r of list) {
      const old = this.items.get(r.id);
      if (old) {
        this.items.set(r.id, { ...old, ...r, imageUrl: r.imageUrl || old.imageUrl, details: r.details || old.details, firstSeenAt: old.firstSeenAt });
      } else {
        const item = { ...r, firstSeenAt: now };
        this.items.set(r.id, item);
        added.push(item);
      }
    }
    this.trim();
    return added;
  }

  trim() {
    if (this.items.size <= MAX_ITEMS) return;
    const sorted = [...this.items.values()].sort((a, b) => b.publishedAt.localeCompare(a.publishedAt));
    this.items = new Map(sorted.slice(0, MAX_ITEMS).map(r => [r.id, r]));
  }

  /**
   * @param {{categories?:string[], regions?:string[], since?:string, before?:string, q?:string, limit?:number}} f
   * `since` filters on firstSeenAt (used for notifications), `before` pages by publishedAt.
   */
  query(f = {}) {
    let list = [...this.items.values()];
    if (f.categories?.length) list = list.filter(r => f.categories.includes(r.category));
    if (f.regions?.length) list = list.filter(r => f.regions.includes(r.region));
    if (f.since) list = list.filter(r => r.firstSeenAt > f.since);
    if (f.q) {
      const q = f.q.toLowerCase();
      list = list.filter(r => `${r.title} ${r.description} ${r.brand || ''}`.toLowerCase().includes(q));
    }
    list.sort((a, b) => b.publishedAt.localeCompare(a.publishedAt) || a.id.localeCompare(b.id));
    if (f.before) list = list.filter(r => r.publishedAt < f.before);
    const offset = Math.max(Number(f.offset) || 0, 0);
    return list.slice(offset, offset + Math.min(Math.max(f.limit || 30, 1), 200));
  }

  save() {
    const tmp = this.file + '.tmp';
    fs.mkdirSync(path.dirname(this.file), { recursive: true });
    fs.writeFileSync(tmp, JSON.stringify({ meta: this.meta, items: [...this.items.values()] }));
    fs.renameSync(tmp, this.file);
  }
}

module.exports = { Store };
