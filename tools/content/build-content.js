// Builds src/data/content/*.json from the crawled citizenshipnz.com pages (scripts/.cache)
// plus a few live pages (FAQ, checklist, updates index, helpful links, practice questions).
// Run: node tools/content/crawl-content.js && node tools/content/build-content.js
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const { get, blocks, inline, clean, BASE } = require('./crawl-content');

const CACHE = path.join(__dirname, '.cache');
const OUT = path.join(__dirname, '..', '..', 'assets', 'data');
fs.mkdirSync(OUT, { recursive: true });
const write = (n, d) => fs.writeFileSync(path.join(OUT, n), JSON.stringify(d));
const read = (n) => JSON.parse(fs.readFileSync(path.join(CACHE, n), 'utf8'));

const slugOf = (href) => {
  const p = href.replace(/^\/|\/$/g, '');
  if (p === 'citizenship-test') return 'citizenship-test';
  if (p === 'citizenship-test/practice') return 'citizenship-test-practice';
  return p.replace(/^guides\//, '');
};
const catId = (t) => t.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const stripSite = (b) => b; // blocks already plain

async function main() {
  const idx = read('guideIndex.json');
  const pages = read('pages.json');

  // ---- Guides
  const categories = [];
  const guides = [];
  for (const sec of idx) {
    const id = catId(sec.title);
    categories.push({ id, title: sec.title });
    for (const c of sec.cards) {
      const pg = pages[c.href];
      if (!pg) continue;
      const slug = slugOf(c.href);
      if (guides.find((g) => g.slug === slug)) continue;
      guides.push({
        slug,
        path: c.href,
        category: id,
        title: c.title,
        heading: pg.title,
        desc: c.desc,
        reviewed: pg.reviewed || null,
        readMinutes: Math.max(2, Math.round(pg.words / 210)),
        lead: pg.lead,
        blocks: pg.blocks,
      });
    }
  }
  write('guides.json', { categories, guides });
  console.log('guides', guides.length);

  // ---- Citizenship test article
  const t = pages['/citizenship-test/'];
  write('citizenshipTest.json', { title: t.title, reviewed: t.reviewed, blocks: t.blocks });

  // ---- Updates
  const up = await get('/updates/');
  const upPages = read('updatePages.json');
  const updates = [];
  const pending = [];
  up('a.blog-card').each((_, a) => {
    const href = up(a).attr('href');
    const pg = upPages[href];
    if (!pg) return;
    const slug = href.replace(/^\/updates\/|\/$/g, '');
    // collect external source links from body
    const sources = [];
    pending.push((async () => {
      const $p = await get(href);
      $p("article a[href^=http]").each((__, l) => {
        const url = $p(l).attr("href");
        if (!/citizenshipnz.com/.test(url) && !sources.find((x) => x.url === url)) sources.push({ label: clean($p(l).text()), url });
      });
    })());
    updates.push({
      slug,
      title: clean(up(a).find('.blog-card-title').text()),
      category: clean(up(a).find('.blog-tag').text()),
      dateLabel: clean(up(a).find('.blog-date').text()),
      summary: clean(up(a).find('.blog-card-excerpt').text()),
      source: sources[0]?.label || 'Department of Internal Affairs / Beehive.govt.nz',
      sources,
      blocks: pg.blocks,
    });
  });
  await Promise.all(pending);
  write('updates.json', updates);
  console.log('updates', updates.length);

  // ---- FAQ
  const f = await get('/faq');
  const cats = [];
  f('article h2').each((_, h) => {
    const items = [];
    let n = f(h).next();
    while (n.length && n.get(0).name !== 'h2') {
      if (n.hasClass('faq-item')) {
        const q = clean(n.find('.faq-q span').first().text());
        const a = blocks(f, n.find('.faq-a').get(0));
        items.push({ q, blocks: a });
      }
      n = n.next();
    }
    if (items.length) cats.push({ id: catId(clean(f(h).text())), title: clean(f(h).text()), items });
  });
  write('faq.json', cats);
  console.log('faq', cats.map((c) => c.title + ':' + c.items.length).join(', '));

  // ---- Checklist
  const cl = await get('/checklist');
  const groups = [];
  cl('section.group').each((_, s) => {
    const $s = cl(s);
    const items = [];
    $s.find('li').each((__, li) => {
      const $li = cl(li);
      const input = $li.find('input').first();
      items.push({
        id: input.attr('data-id'),
        title: clean($li.find('.t').first().text()),
        note: clean($li.find('.note').first().text()) || undefined,
        variant: $li.attr('data-v') === 'paper' ? 'paper' : $li.attr('data-v') === 'online' ? 'online' : undefined,
      });
    });
    groups.push({
      id: $s.attr('data-g'),
      title: clean($s.find('h2').first().text()),
      optional: !!$s.find('.badge').length,
      badge: clean($s.find('.badge').first().text()) || undefined,
      items,
    });
  });
  const intro = clean(cl('main p').first().text());
  write('checklist.json', { intro, groups });
  console.log('checklist groups', groups.length, groups.map((g) => g.items.length).join(','));

  // ---- Legal + about + helpful links
  const privacy = pages['/privacy'];
  const terms = pages['/terms'];
  write('legal.json', {
    privacy: { title: privacy.title, reviewed: privacy.reviewed, blocks: privacy.blocks },
    terms: { title: terms.title, reviewed: terms.reviewed, blocks: terms.blocks },
  });
  const about = pages['/about'];
  write('about.json', { title: about.title, blocks: about.blocks });

  const hl = await get('/helpful-links');
  const hgroups = [];
  let cur = null;
  hl('article').children().each((_, el) => {
    const $e = hl(el);
    if (el.name === 'h2') { cur = { title: clean($e.text()), links: [] }; hgroups.push(cur); return; }
    if (!cur) return;
    $e.find('a[href^="http"]').each((__, a) => {
      const title = clean(hl(a).text());
      const url = hl(a).attr('href');
      const desc = clean(hl(a).closest('div,li,section').find('p').first().text());
      if (title && !cur.links.find((l) => l.url === url)) cur.links.push({ title, url, desc });
    });
  });
  write('helpfulLinks.json', hgroups.filter((g) => g.links.length));
  console.log('helpful', hgroups.map((g) => g.title + ':' + g.links.length).join(', '));

  // ---- Practice questions (written by CitizenshipNZ from official sources)
  const raw = await fetch(BASE + '/citizenship-test/practice/questions.js?v=1').then((r) => r.text());
  const w = {};
  vm.runInNewContext(raw, { window: w });
  const D = w.CNZ_QUIZ;
  const sources = {};
  Object.entries(D.S).forEach(([k, v]) => (sources[k] = { name: v[0], url: v[1] }));
  write('questions.json', {
    topics: D.TOPICS.map((x) => ({ id: x.k, name: x.n })),
    sources,
    // The correct answer is options[0] in the source data; the app shuffles at runtime.
    questions: D.Q.map((q, i) => ({ id: `q${i + 1}`, topic: q.t, source: q.s, question: q.q, options: q.o, explanation: q.e })),
  });
  console.log('questions', D.Q.length);
}
main().catch((e) => { console.error(e); process.exit(1); });
