const CATEGORIES = ['All', 'Beach', 'Mountain', 'Adventure', 'Cultural', 'Wildlife'];
const inr = new Intl.NumberFormat('en-IN', { style: 'currency', currency: 'INR', maximumFractionDigits: 0 });

const grid = document.getElementById('grid');
const filters = document.getElementById('filters');
const servedBy = document.getElementById('served-by');

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function renderCard(p) {
  const card = el('article', 'card');
  card.append(el('span', 'tag', p.category));
  card.append(el('h3', null, p.title));
  card.append(el('p', 'muted', `${p.destination} · ${p.days} days`));

  const price = el('p', 'price');
  if (p.discountPercent > 0) {
    price.append(el('s', 'muted', inr.format(p.price)), ' ');
    price.append(el('span', 'badge', `-${p.discountPercent}%`), ' ');
  }
  price.append(el('strong', null, inr.format(p.finalPrice)));
  card.append(price);
  return card;
}

async function loadPackages(category) {
  grid.textContent = 'Loading…';
  try {
    const query = category && category !== 'All' ? `?category=${encodeURIComponent(category)}` : '';
    const res = await fetch(`/api/packages${query}`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const list = await res.json();
    grid.replaceChildren(...list.map(renderCard));
    if (!list.length) grid.textContent = 'No packages in this category.';
  } catch (err) {
    grid.textContent = 'Could not load packages. Is the backend reachable?';
  }
}

async function loadInfo() {
  try {
    const info = await (await fetch('/api/info')).json();
    servedBy.textContent = `Backend pod: ${info.pod} · version: ${info.version}`;
  } catch (err) {
    servedBy.textContent = 'Backend: unreachable';
  }
}

CATEGORIES.forEach((c, i) => {
  const btn = el('button', i === 0 ? 'chip active' : 'chip', c);
  btn.addEventListener('click', () => {
    filters.querySelectorAll('.chip').forEach((b) => b.classList.remove('active'));
    btn.classList.add('active');
    loadPackages(c);
  });
  filters.append(btn);
});

loadPackages('All');
loadInfo();
