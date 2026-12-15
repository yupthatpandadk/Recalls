const test = require('node:test');
const assert = require('node:assert');
const fvst = require('../src/sources/fvst');
const sg = require('../src/sources/safetygate');
const cpsc = require('../src/sources/cpsc');
const fda = require('../src/sources/fda');
const { categorize } = require('../src/categories');
const { Store } = require('../src/store');
const os = require('os');
const path = require('path');

test('Fødevarestyrelsen RSS', () => {
  const xml = `<?xml version="1.0" encoding="utf-8"?><rss version="2.0"><channel><title>Tilbagekaldte</title>
  <item><title>Listeria i laksefrikadeller</title>
  <link>https://www.foedevarestyrelsen.dk/nyheder/tilbagekaldte-produkter/2026/dec/listeria-i-laksefrikadeller</link>
  <description>Virksomheden tilbagekalder laksefrikadeller, da der er fundet listeria..</description>
  <pubDate>Wed, 09 Dec 2026 10:52:06 GMT</pubDate><guid>x</guid></item>
  <item><title>Salmonella i hundefoder</title><link>https://www.foedevarestyrelsen.dk/nyheder/tilbagekaldte-produkter/2026/dec/hundefoder</link>
  <description>Hundefoder kaldes tilbage..</description><pubDate>Tue, 01 Dec 2026 10:12:45 GMT</pubDate></item>
  </channel></rss>`;
  const items = fvst.parse(xml);
  assert.equal(items.length, 2);
  assert.equal(items[0].id, 'fvst:listeria-i-laksefrikadeller');
  assert.equal(items[0].region, 'DK');
  assert.equal(items[0].publishedAt, '2026-12-09T10:52:06.000Z');
  assert.ok(items[0].description.endsWith('…'));
  assert.equal(categorize(items[0], 'food'), 'food');
  assert.equal(categorize(items[1], 'food'), 'pets');
});

test('FVST article text and og:image', () => {
  const html = '<html><main><h1>Listeria</h1><p>Produkt: Laksefrikadeller 400 g.</p><p>Bedst før 12.12.2026.</p></main></html>';
  assert.match(fvst.articleText(html), /Bedst før/);
});

test('Safety Gate list + report', () => {
  const list = `<Safety-Gate><weeklyReport><report_language>en</report_language><reference>Report-2026-49</reference>
    <publicationDate>11/12/2026</publicationDate><year>2026</year><month>12</month><day>11</day><week>49</week>
    <URL>https://ec.europa.eu/safety-gate-alerts/api/download/weeklyReport/detail/xml/10000335?language=en&amp;search=WEB_REPORT%7C:%7C10000335,</URL></weeklyReport></Safety-Gate>`;
  const reps = sg.parseList(list);
  assert.equal(reps.length, 1);
  assert.ok(reps[0].url.includes('&search='));

  const report = `<Safety-Gate xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><report_date>11/12/2026</report_date>
   <notifications xsi:type="x"><order>1</order><caseNumber>SR/03572/26</caseNumber><publicationDate>09-12-2026</publicationDate>
   <reference><![CDATA[https://ec.europa.eu/safety-gate-alerts/screen/webReport/alertDetail/10120000]]></reference>
   <category>Toys</category><product>Sand-filled toy</product><brand>Trendhaus</brand><name>Carrot</name>
   <type_numberOfModel>967176</type_numberOfModel><batchNumber xsi:nil="true"/><barcode>4032722967176</barcode>
   <riskType>Chemical</riskType><danger>The sand contains asbestos.</danger><measures>Recall from end users</measures>
   <URLrecall xsi:nil="true"/><description>Stretching toy shaped like a carrot.</description><notifyingCountry>Germany</notifyingCountry>
   <countryOfOrigin>China</countryOfOrigin><type>Consumer</type><level>Serious risk</level>
   <pictures><picture>https://ec.europa.eu/safety-gate-alerts/public/api/notification/image/11247355</picture>
   <picture>https://ec.europa.eu/safety-gate-alerts/public/api/notification/image/11247356</picture></pictures></notifications>
   <notifications><caseNumber>A12/00001/26</caseNumber><publicationDate>09-12-2026</publicationDate><category>Motor vehicles</category>
   <product>Passenger car</product><brand>Volkswagen</brand><name>ID. Buzz</name><pictures><picture>https://ec.europa.eu/x/1</picture></pictures></notifications>
   </Safety-Gate>`;
  const items = sg.parseReport(report);
  assert.equal(items.length, 2);
  const a = items[0];
  assert.equal(a.id, 'eu:SR-03572-26');
  assert.equal(a.title, 'Sand-filled toy: Trendhaus Carrot');
  assert.equal(a.imageUrl, 'https://ec.europa.eu/safety-gate-alerts/public/api/notification/image/11247355');
  assert.equal(a.images.length, 2);
  assert.equal(a.publishedAt, '2026-12-09T12:00:00.000Z');
  assert.match(a.description, /asbestos/);
  assert.ok(!a.details.includes('Batch'));
  assert.equal(categorize(a), 'children');
  assert.equal(categorize(items[1]), 'vehicles');
});

test('CPSC JSON', () => {
  const items = cpsc.parse([{ RecallID: 1, RecallNumber: '27001', RecallDate: '2026-12-04T00:00:00', Title: 'Acme Space Heaters Recalled Due to Fire Hazard',
    Description: 'This recall involves Acme space heaters.', URL: 'https://www.cpsc.gov/Recalls/2027/acme',
    Images: [{ URL: 'https://www.cpsc.gov/s3fs-public/heater.jpg' }], Hazards: [{ Name: 'Fire hazard' }],
    Products: [{ Name: 'Acme Space Heater', Type: 'Heaters' }], Manufacturers: [{ Name: 'Acme' }], Remedies: [{ Name: 'Refund' }] }]);
  assert.equal(items[0].id, 'cpsc:27001');
  assert.equal(items[0].imageUrl, 'https://www.cpsc.gov/s3fs-public/heater.jpg');
  assert.equal(items[0].hazard, 'Fire hazard');
  assert.ok(['electronics', 'home'].includes(categorize(items[0])));
});

test('FDA RSS', () => {
  const xml = `<rss><channel><item><title>Frankie's Organic Issues Allergy Alert on Undeclared Milk in Vegan Cheddar</title>
   <link>https://www.fda.gov/safety/recalls-market-withdrawals-safety-alerts/frankies-organic-issues-allergy-alert</link>
   <description>Frankie's Organic is recalling vegan cheddar because it may contain undeclared milk.</description>
   <pubDate>Sun, 09 Aug 2026 00:00:00 EST</pubDate></item>
   <item><title>Par Pharmaceutical Recalls One Lot of Treprostinil Injection</title><link>https://www.fda.gov/safety/x/par</link>
   <description>Lack of sterility assurance.</description><pubDate>Mon, 10 Aug 2026 00:00:00 EST</pubDate></item></channel></rss>`;
  const items = fda.parse(xml);
  assert.equal(items[0].publishedAt, '2026-08-09T05:00:00.000Z');
  assert.equal(categorize(items[0], 'food'), 'food');
  assert.equal(categorize(items[1], 'food'), 'health');
});

test('categorizer avoids false matches', () => {
  assert.equal(categorize({ title: 'Company recalled carrot cake made with almonds', description: '' }, 'food'), 'food');
});

test('store query + since', () => {
  const s = new Store(path.join(os.tmpdir(), `recalls-test-${Date.now()}.json`));
  s.upsert([
    { id: 'a', title: 'A', publishedAt: '2026-12-01T00:00:00Z', category: 'food', region: 'DK' },
    { id: 'b', title: 'B', publishedAt: '2026-12-05T00:00:00Z', category: 'children', region: 'EU' }
  ]);
  assert.deepEqual(s.query().map(r => r.id), ['b', 'a']);
  assert.deepEqual(s.query({ categories: ['food'] }).map(r => r.id), ['a']);
  assert.deepEqual(s.query({ regions: ['EU'] }).map(r => r.id), ['b']);
  assert.equal(s.query({ before: '2026-12-05T00:00:00Z' })[0].id, 'a');
  const t = new Date().toISOString();
  const added = s.upsert([{ id: 'c', title: 'C', publishedAt: '2026-12-06T00:00:00Z', category: 'food', region: 'US' }]);
  assert.equal(added.length, 1);
  assert.deepEqual(s.query({ since: new Date(Date.parse(t) - 1).toISOString() }).map(r => r.id), ['c']);
  s.save();
});

test('store offset paging', () => {
  const s = new Store(path.join(os.tmpdir(), `recalls-off-${Date.now()}.json`));
  s.upsert(Array.from({ length: 5 }, (_, i) => ({ id: 'x' + i, title: 'X', publishedAt: '2026-12-09T12:00:00.000Z', category: 'toys', region: 'EU' })));
  const a = s.query({ limit: 3 }), b = s.query({ limit: 3, offset: 3 });
  assert.equal(a.length + b.length, 5);
  assert.equal(new Set([...a, ...b].map(r => r.id)).size, 5);
});

test('barcodes: extraction, Safety Gate field, lookup', () => {
  const { extractBarcodes, splitCodes } = require('../src/http');
  assert.deepEqual(extractBarcodes('Produkt: Frikadeller. EAN-nummer: 5701234567892. Bedst før 12.12.2026'), ['5701234567892']);
  assert.deepEqual(extractBarcodes('UPC 0 12345 67890 5'), ['012345678905']);
  assert.deepEqual(splitCodes('4032722967176, 4032722967183'), ['4032722967176', '4032722967183']);
  const s = new Store(path.join(os.tmpdir(), `recalls-bc-${Date.now()}.json`));
  s.upsert([{ id: 'u', title: 'U', publishedAt: '2026-12-01T00:00:00Z', category: 'food', region: 'US', barcodes: ['012345678905'] }]);
  assert.equal(s.byBarcode('0012345678905').length, 1, 'EAN-13 form of a UPC-A');
  assert.equal(s.byBarcode('12345678905').length, 1);
  assert.equal(s.byBarcode('999').length, 0);
});

test('Safety Gate notified by Denmark counts as DK, serious flag', () => {
  const xml = `<Safety-Gate><notifications><caseNumber>SR/1/26</caseNumber><publicationDate>01-12-2026</publicationDate>
    <category>Toys</category><product>Doll</product><notifyingCountry>Denmark</notifyingCountry><level>Serious risk</level>
    <barcode>5712345678901</barcode></notifications></Safety-Gate>`;
  const [r] = sg.parseReport(xml);
  assert.equal(r.region, 'DK');
  assert.equal(r.serious, true);
  assert.deepEqual(r.barcodes, ['5712345678901']);
});

test('search with several comma words', () => {
  const s = new Store(path.join(os.tmpdir(), `recalls-q-${Date.now()}.json`));
  s.upsert([
    { id: '1', title: 'Lidl salami', description: '', publishedAt: '2026-12-01T00:00:00Z', category: 'food', region: 'DK' },
    { id: '2', title: 'IKEA lamp', description: '', publishedAt: '2026-12-02T00:00:00Z', category: 'home', region: 'EU' },
    { id: '3', title: 'Other', description: '', publishedAt: '2026-12-03T00:00:00Z', category: 'home', region: 'EU' }
  ]);
  assert.deepEqual(s.query({ q: 'lidl, ikea' }).map(r => r.id), ['2', '1']);
});

test('best-before dates and sections', () => {
  const { extractBestBefore, sectionsFromHtml, datesIn } = require('../src/http');
  assert.deepEqual(extractBestBefore('Pama grødris\nNettovægt 450 g\nBedst før dato: 14-03-2028'), ['14/03/2028']);
  assert.deepEqual(extractBestBefore('Mindst holdbar til 1.2.28 og 03.02.2028. Batch 123'), ['01/02/2028', '03/02/2028']);
  assert.deepEqual(extractBestBefore('Sidste anvendelsesdato: 5. januar 2027'), ['05/01/2027']);
  assert.deepEqual(extractBestBefore('Best By 03/14/2028', true), ['14/03/2028']);
  assert.deepEqual(extractBestBefore('Bedst før ikke oplyst'), []);
  assert.deepEqual(datesIn('2026-12-09'), ['09/12/2026']);
  const html = `<html><main><h1>Biller i grødris</h1><figure><img src="x.jpg"></figure>
    <h2>Hvilken fødevare tilbagekaldes</h2><p>Pama grødris</p><p>Nettovægt 450 g</p><p>Bedst før dato: 14-03-2028</p>
    <h2>Hvor er produktet solgt</h2><p>Produktet er solgt i Rema1000, Netto, Meny og Spar butikker i hele landet.</p>
    <h2>Hvorfor tilbagekaldes produktet</h2><p>Der er risiko for, at der kan være biller i produktet.</p>
    <h2>Kontakt</h2><p>Ring til os</p></main></html>`;
  const s = sectionsFromHtml(html);
  assert.deepEqual(s.map(x => x.title), ['Hvilken fødevare tilbagekaldes', 'Hvor er produktet solgt', 'Hvorfor tilbagekaldes produktet']);
  assert.match(s[0].text, /Nettovægt 450 g/);
  assert.match(s[0].text, /\n/);
});

test('FVST page without <main>: sections, facts, barcode, dates, category', () => {
  const html = `<html><body><header><nav>Menu</nav></header><div class="page"><h1>Tilbagekald - Risiko for rester af rengøringsmiddel i rugbrød</h1>
    <p>Kohberg Bakery Group A/S tilbagekalder Kohberg Smørrebrødet.</p>
    <h2>Hvilken fødevare tilbagekaldes</h2><p>Kohberg Smørrebrødet<br>Stregkode: 5701246046337<br>Nettovægt: 600 g<br>Bedst før: 19.12.2026 og 20.12.2026<br>Chipkoder: 1912M5, 1912M8, 2012M5 og 2012M8</p>
    <h2>Hvor er produktet solgt</h2><p>Brugsen, 365discount, SuperBrugsen, Kvickly, Meny, Spar, Løvbjerg og Superland på Fyn og i Jylland.</p>
    <h2>Hvorfor tilbagekaldes produktet</h2><p>Der kan være rester af rengøringsmiddel i produktet.</p>
    </div><footer>Fødevarestyrelsen</footer></body></html>`;
  const body = fvst.articleText(html);
  assert.ok(body, 'article text without <main>');
  const { extractFacts, extractBarcodes, extractBestBefore, sectionsFromHtml } = require('../src/http');
  const facts = extractFacts(body);
  const get = l => facts.find(f => f.label === l)?.value;
  assert.equal(get('Stregkode'), '5701246046337');
  assert.equal(get('Vægt'), '600 g');
  assert.match(get('Lot / batch'), /1912M5/);
  assert.deepEqual(extractBestBefore(body), ['19/12/2026', '20/12/2026']);
  assert.deepEqual(extractBarcodes(body), ['5701246046337']);
  assert.equal(sectionsFromHtml(html).length, 3);
  assert.equal(fvst.category({ title: 'Tilbagekald - Risiko for rester af rengøringsmiddel i rugbrød', description: '' }), 'food');
  assert.equal(fvst.category({ title: 'Tilbagekald: For højt indhold af cadmium i Hakket Chili', description: '' }), 'food');
  assert.equal(fvst.category({ title: 'Salmonella i hundefoder', description: '' }), 'pets');
  assert.equal(fvst.category({ title: 'Melamin i kopper til børn', description: 'fødevarekontaktmateriale' }), 'home');
  assert.equal(fda.category({ title: 'Company Recalls Ibuprofen Tablets', description: '' }), 'health');
  assert.equal(fda.category({ title: 'Undeclared Milk in Cookies', description: '' }), 'food');
});

test('barcode lookup falls back to text', () => {
  const s = new Store(path.join(os.tmpdir(), `recalls-bt-${Date.now()}.json`));
  s.upsert([{ id: 'f', title: 'Rugbrød', description: '', details: 'Stregkode: 5701 2460 46337', publishedAt: '2026-12-14T00:00:00Z', category: 'food', region: 'DK' }]);
  assert.equal(s.byBarcode('5701246046337').length, 1);
});
