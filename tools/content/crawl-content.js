// Crawls citizenshipnz.com pages into structured JSON for the mobile app.
const cheerio = require('cheerio');
const fs = require('fs');
const path = require('path');
const BASE = 'https://citizenshipnz.com';
const OUT = process.argv[2] || path.join(__dirname, '.cache');

// Set CNZ_SITE_DIR to a checkout of the website to read pages from disk instead of the live site.
function localFile(p) {
  const root = process.env.CNZ_SITE_DIR;
  const clean = p.split(/[?#]/)[0].replace(/^\//, '');
  const candidates = clean === '' || clean.endsWith('/') ? [clean + 'index.html'] : [clean + '.html', clean + '/index.html', clean];
  return candidates.map((c) => path.join(root, c)).find((f) => fs.existsSync(f) && fs.statSync(f).isFile());
}

async function get(p) {
  if (process.env.CNZ_SITE_DIR) {
    const f = localFile(p);
    if (!f) throw new Error(p + ' not found in ' + process.env.CNZ_SITE_DIR);
    return cheerio.load(fs.readFileSync(f, 'utf8'));
  }
  const r = await fetch(BASE + p, { redirect: 'follow' });
  if (!r.ok) throw new Error(p + ' ' + r.status);
  return cheerio.load(await r.text());
}
const clean = (s) => s.replace(/\s+/g, ' ').trim();

function inline($, el) {
  const segs = [];
  const walk = (node, ctx) => {
    if (node.type === 'text') {
      const t = node.data.replace(/\s+/g, ' ');
      if (t) segs.push({ t, ...(ctx.b ? { b: 1 } : {}), ...(ctx.h ? { h: ctx.h } : {}) });
    } else if (node.type === 'tag') {
      if (node.name === 'br') { segs.push({ t: '\n' }); return; }
      if (['script', 'style', 'svg', 'form', 'button', 'input'].includes(node.name)) return;
      const c = { ...ctx };
      if (node.name === 'strong' || node.name === 'b') c.b = 1;
      if (node.name === 'a') c.h = $(node).attr('href');
      (node.children || []).forEach((ch) => walk(ch, c));
    }
  };
  (el.children || []).forEach((ch) => walk(ch, {}));
  // trim edges and merge
  if (segs.length) { segs[0].t = segs[0].t.replace(/^\s+/, ''); segs[segs.length - 1].t = segs[segs.length - 1].t.replace(/\s+$/, ''); }
  return segs.filter((s) => s.t);
}

function blocks($, root) {
  const out = [];
  const handle = (el) => {
    const $el = $(el);
    const n = el.name;
    if (!n) return;
    const cls = $el.attr('class') || '';
    if (/blog-toc|cta|lead-|newsletter|share|breadcrumb|byline|pagehero|related|author/.test(cls) && !/note-box|answer-box/.test(cls)) return;
    if (n === 'h2' || n === 'h3' || n === 'h4') {
      const t = clean($el.text());
      if (t) out.push({ type: n === 'h2' ? 'h2' : 'h3', text: t });
    } else if (n === 'p') {
      const s = inline($, el);
      if (s.length) out.push({ type: 'p', segs: s });
    } else if (n === 'ul' || n === 'ol') {
      const items = $el.children('li').map((_, li) => [inline($, li)]).get().filter((x) => x.length);
      if (items.length) out.push({ type: n === 'ol' ? 'ol' : 'ul', items });
    } else if (n === 'table') {
      const rows = $el.find('tr').map((_, tr) => [$(tr).find('th,td').map((__, c) => clean($(c).text())).get()]).get();
      if (rows.length) out.push({ type: 'table', rows });
    } else if (n === 'blockquote') {
      const s = inline($, el);
      if (s.length) out.push({ type: 'quote', segs: s });
    } else if (n === 'div' || n === 'section' || n === 'details' || n === 'aside' || n === 'figure') {
      if (/note-box|answer-box|callout/.test(cls)) {
        const title = clean($el.children('h4,h3,strong').first().text());
        const inner = [];
        const sub = blocks($, el);
        sub.forEach((b) => { if (!(b.type === 'h3' && b.text === title)) inner.push(b); });
        if (inner.length) out.push({ type: 'callout', title, blocks: inner });
      } else {
        $el.children().each((_, c) => handle(c));
      }
    }
  };
  $(root).children().each((_, c) => handle(c));
  return out;
}

async function page(p) {
  const $ = await get(p);
  $('script,style,noscript').remove();
  const hero = $('.pagehero').first();
  const title = clean(hero.find('h1').first().text()) || clean($('h1').first().text());
  const tag = clean(hero.find('.tag').first().text());
  const time = hero.find('time').first().attr('datetime') || '';
  const lead = clean($('.pagehero p').not('.tag,.byline').first().text());
  const article = $('article').first().length ? $('article').first() : $('main').first();
  const b = blocks($, article.get(0));
  const words = clean(article.text()).split(' ').length;
  return { path: p, title, tag, reviewed: time, lead, blocks: b, words, metaDesc: $('meta[name=description]').attr('content') || '' };
}

async function main() {
  fs.mkdirSync(OUT, { recursive: true });
  const idx = await get('/guides/');
  // Guide index: sections with cards
  const sections = [];
  idx('h2').each((_, h) => {
    const title = clean(idx(h).text());
    const wrap = idx(h).closest('section, div').length ? idx(h).parent() : null;
    const cards = [];
    idx(h).parent().find('a[href]').each((__, a) => {
      const href = idx(a).attr('href');
      if (!href || href.startsWith('#')) return;
      const t = clean(idx(a).find('h3,h4,strong').first().text());
      const d = clean(idx(a).find('p').first().text());
      if (t) cards.push({ href, title: t, desc: d });
    });
    if (cards.length) sections.push({ title, cards });
  });
  fs.writeFileSync(path.join(OUT, 'guideIndex.json'), JSON.stringify(sections, null, 1));
  console.log('sections', sections.map((s) => s.title + ':' + s.cards.length));

  const guidePaths = [...new Set(sections.flatMap((s) => s.cards.map((c) => c.href)).filter((h) => h.startsWith('/guides/') || h.startsWith('/citizenship-test')))];
  const pages = {};
  for (const p of guidePaths) {
    try { pages[p] = await page(p); console.log('ok', p, pages[p].words); } catch (e) { console.log('FAIL', p, e.message); }
  }
  // extra pages
  for (const p of ['/citizenship-test/', '/citizenship-test/practice/', '/about', '/privacy', '/terms', '/helpful-links', '/guides/documents/']) {
    try { pages[p] = await page(p); console.log('ok', p, pages[p].words); } catch (e) { console.log('FAIL', p, e.message); }
  }
  // updates
  const up = await get('/updates/');
  const updates = [];
  up('a[href^="/updates/"]').each((_, a) => {
    const href = up(a).attr('href');
    if (href === '/updates/' || updates.find((u) => u.href === href)) return;
    const card = up(a).closest('article,li,div');
    updates.push({ href });
  });
  const updPages = {};
  for (const u of updates) {
    try { updPages[u.href] = await page(u.href); console.log('ok', u.href, updPages[u.href].words); } catch (e) { console.log('FAIL', u.href, e.message); }
  }
  fs.writeFileSync(path.join(OUT, 'pages.json'), JSON.stringify(pages));
  fs.writeFileSync(path.join(OUT, 'updatePages.json'), JSON.stringify(updPages));
}
module.exports = { get, inline, blocks, page, clean, BASE };
if (require.main === module) main();
