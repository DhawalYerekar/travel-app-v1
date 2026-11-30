const { test, before, after } = require('node:test');
const assert = require('node:assert');
const server = require('../src/server');

let base;

before(async () => {
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => server.close());

test('GET /api/health returns ok', async () => {
  const res = await fetch(`${base}/api/health`);
  assert.strictEqual(res.status, 200);
  assert.deepStrictEqual(await res.json(), { status: 'ok' });
});

test('GET /api/packages returns priced list', async () => {
  const res = await fetch(`${base}/api/packages`);
  const body = await res.json();
  assert.strictEqual(res.status, 200);
  assert.ok(body.length >= 5);
  const goa = body.find((p) => p.id === 1);
  assert.strictEqual(goa.finalPrice, 12000); // 15000 - 20%
});

test('GET /api/packages?category filters', async () => {
  const body = await (await fetch(`${base}/api/packages?category=beach`)).json();
  assert.ok(body.length > 0 && body.every((p) => p.category === 'Beach'));
});

test('GET /api/packages/:id returns 404 for unknown id', async () => {
  const res = await fetch(`${base}/api/packages/999`);
  assert.strictEqual(res.status, 404);
});

test('GET /api/info exposes pod name', async () => {
  const body = await (await fetch(`${base}/api/info`)).json();
  assert.ok(body.pod);
});
