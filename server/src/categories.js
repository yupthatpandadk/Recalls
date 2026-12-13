// The categories people can pick for notifications.
// `keywords` are matched (lower-case) against title + description + source category.
const CATEGORIES = [
  {
    id: 'food', name: 'Mad & drikke', icon: 'restaurant',
    keywords: ['food', 'fødevare', ' mad ', 'salmonella', 'listeria', 'e. coli', 'allergen', 'undeclared', 'allergi',
      'gluten', 'mælk', 'milk', 'peanut', 'jordnød', 'nød', 'chokolade', 'chocolate', 'snack', 'cheese', ' ost',
      'kød', 'meat', 'fisk', 'fish', 'salat', 'salad', 'juice', 'drik', 'beverage', 'bread', 'brød', 'krydderi',
      'spice', 'frugt', 'fruit', 'grønt', 'vegetable', 'sauce', 'kosttilskud', 'supplement', 'mycotoxin', 'aflatoxin',
      'ethylenoxid', 'ethylene oxide', 'botulism', 'mug', 'mold', 'skimmel', 'glas', 'fremmedlegeme', 'foreign']
  },
  {
    id: 'children', name: 'Børn & legetøj', icon: 'toys',
    keywords: ['toy', 'legetøj', 'child', 'børn', 'barn', 'baby', 'infant', 'spæd', 'crib', 'stroller', 'barnevogn',
      'pacifier', ' sut', 'childcare', 'high chair', 'højstol', 'stair gate', 'trappegitter', 'teether', 'doll', 'dukke',
      'bassinet', 'puzzle', 'slime']
  },
  {
    id: 'electronics', name: 'Elektronik', icon: 'electrical_services',
    keywords: ['electrical', 'electric', 'elektr', 'charger', 'oplader', 'battery', 'batteri', 'lithium', 'cable',
      'kabel', 'adapter', 'power bank', 'powerbank', 'lamp', 'lighting', 'lampe', ' led ', 'heater', 'varmeapparat',
      'e-bike', 'e-scooter', 'løbehjul', 'hoverboard', 'headphone', 'høretelefon', 'phone', 'telefon', 'laptop',
      'extension cord', 'forlængerledning', 'plug', ' stik', 'smoke alarm', 'røgalarm', 'electric shock', 'elektrisk stød']
  },
  {
    id: 'cosmetics', name: 'Kosmetik & pleje', icon: 'face_retouching_natural',
    keywords: ['cosmetic', 'kosmetik', 'shampoo', 'cream', 'creme', 'lotion', 'soap', 'sæbe', 'makeup', 'make-up',
      'nail', 'neglelak', 'perfume', 'parfume', 'tattoo', 'tatovering', 'hair dye', 'hårfarve', 'sunscreen', 'solcreme',
      'deodorant', 'shower gel', 'body wash', 'skin', 'hud', 'tandpasta', 'toothpaste']
  },
  {
    id: 'vehicles', name: 'Biler & køretøjer', icon: 'directions_car',
    keywords: ['motor vehicle', 'vehicle', ' car ', ' bil ', 'køretøj', 'motorcycle', 'motorcykel', 'truck', 'airbag',
      'brake', 'bremse', 'tyre', 'tire', ' dæk', 'seat belt', ' sele', 'steering', 'styring', ' atv ', 'trailer',
      'bicycle', 'cykel', 'helmet', 'hjelm']
  },
  {
    id: 'home', name: 'Hjem & have', icon: 'home',
    keywords: ['furniture', 'møbel', 'chair', ' stol', 'table', ' bord', 'kitchen', 'køkken', 'cookware', ' pan ', 'gryde',
      'decorative', 'dekoration', 'candle', 'stearinlys', 'garden', 'haveredskab', 'havemøbel', 'tool', 'værktøj', 'ladder', 'stige',
      'chemical', 'kemi', 'cleaning', 'rengøring', 'detergent', 'vaskemiddel', 'gas', 'grill', 'fireworks',
      'fyrværkeri', 'dresser', 'kommode', 'blind', 'gardin', 'mattress', 'madras', 'heater', 'fireplace', 'pejs',
      'food contact', 'fødevarekontakt', 'krus', 'bottle', 'flaske']
  },
  {
    id: 'clothing', name: 'Tøj & tilbehør', icon: 'checkroom',
    keywords: ['clothing', 'textile', 'tøj', 'jacket', 'jakke', 'hoodie', 'drawstring', 'snøre', 'shoe', ' sko ',
      'jewellery', 'jewelry', 'smykke', 'necklace', 'halskæde', 'bracelet', 'armbånd', 'earring', 'ørering', ' bag ',
      'taske', 'sunglasses', 'solbriller', 'pajama', 'pyjamas', 'nattøj', 'cadmium', 'nickel']
  },
  {
    id: 'health', name: 'Medicin & sundhed', icon: 'medication',
    keywords: ['drug', 'medicin', 'tablet', 'capsule', 'kapsel', 'injection', 'injektion', 'pharmaceutical',
      'pharma', 'device', 'medical', 'medicinsk', 'syringe', 'sprøjte', 'ointment', 'salve', 'eye drop', 'øjendråber',
      'sterility', 'sterile', 'steril', 'mask', 'maske', 'thermometer', 'contact lens', 'linse', 'insulin',
      'protective equipment', 'værnemiddel']
  },
  {
    id: 'pets', name: 'Dyr & foder', icon: 'pets',
    keywords: [' pet ', 'pets', 'dog', 'hund', ' cat ', ' kat ', 'kitten', 'puppy', 'hvalp', 'animal feed', 'foder', 'treats',
      'godbid', 'bird', 'fugl', 'horse', ' hest', 'kibble']
  },
  { id: 'other', name: 'Andet', icon: 'category', keywords: [] }
];

const IDS = CATEGORIES.map(c => c.id);

// Direct mapping of the EU Safety Gate's own product categories.
const SAFETY_GATE_MAP = {
  'toys': 'children',
  'childcare articles and children\'s equipment': 'children',
  'electrical appliances and equipment': 'electronics',
  'lighting equipment': 'electronics',
  'lighting chains': 'electronics',
  'communication and media equipment': 'electronics',
  'cosmetics': 'cosmetics',
  'motor vehicles': 'vehicles',
  'motorcycles': 'vehicles',
  'clothing, textiles and fashion items': 'clothing',
  'jewellery': 'clothing',
  'furniture': 'home',
  'kitchen/cooking accessories': 'home',
  'decorative articles': 'home',
  'hand tools': 'home',
  'machinery': 'home',
  'gas appliances and components': 'home',
  'chemical products': 'home',
  'food-imitating products': 'children',
  'gadgets': 'home',
  'hobby/sports equipment': 'other',
  'sports equipment': 'other',
  'protective equipment': 'health',
  'personal protective equipment': 'health',
  'medical devices': 'health',
  'laser pointers': 'electronics',
  'pyrotechnic articles': 'home',
  'recreational crafts': 'vehicles',
  'construction products': 'home',
  'stationery': 'children',
  'pet articles': 'pets'
};

function score(text, cat) {
  let s = 0;
  for (const k of cat.keywords) if (text.includes(k)) s += k.length > 4 ? 2 : 1;
  return s;
}

/**
 * Picks the best category.
 * @param {object} r recall with title, description, sourceCategory
 * @param {string} [fallback] category to use when nothing matches
 */
function categorize(r, fallback = 'other') {
  const sc = (r.sourceCategory || '').toLowerCase().trim();
  if (sc && SAFETY_GATE_MAP[sc]) return SAFETY_GATE_MAP[sc];
  const text = ` ${(r.title || '')} ${(r.description || '')} ${sc} `.toLowerCase();
  let best = null, bestScore = 0;
  for (const c of CATEGORIES) {
    const s = score(text, c);
    if (s > bestScore) { best = c.id; bestScore = s; }
  }
  return best || fallback;
}

module.exports = { CATEGORIES, IDS, categorize, SAFETY_GATE_MAP };
