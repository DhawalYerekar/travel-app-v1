const http = require('http');
const os = require('os');
const { packages } = require('./data');

const PORT = process.env.PORT || 5000;
const VERSION = process.env.APP_VERSION || 'dev';

const withPrice = (p) => ({
  ...p,
  finalPrice: Math.round(p.price - (p.price * p.discountPercent) / 100),
});

function send(res, status, body) {
  const payload = JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': 'application/json',
    'Content-Length': Buffer.byteLength(payload),
  });
  res.end(payload);
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  const path = url.pathname.replace(/\/+$/, '') || '/';

  if (req.method !== 'GET') return send(res, 405, { message: 'Method not allowed' });

  // Used by Kubernetes liveness/readiness probes
  if (path === '/api/health') return send(res, 200, { status: 'ok' });

  // Shows which pod answered - handy to demonstrate load balancing across replicas
  if (path === '/api/info') {
    return send(res, 200, { pod: os.hostname(), version: VERSION, uptimeSeconds: Math.round(process.uptime()) });
  }

  if (path === '/api/packages') {
    const category = url.searchParams.get('category');
    const list = packages
      .filter((p) => !category || p.category.toLowerCase() === category.toLowerCase())
      .map(withPrice);
    return send(res, 200, list);
  }

  const match = path.match(/^\/api\/packages\/(\d+)$/);
  if (match) {
    const pkg = packages.find((p) => p.id === Number(match[1]));
    return pkg ? send(res, 200, withPrice(pkg)) : send(res, 404, { message: 'Package not found' });
  }

  return send(res, 404, { message: 'Route not found' });
});

if (require.main === module) {
  server.listen(PORT, () => console.log(`Backend listening on port ${PORT} (version ${VERSION})`));
  // Graceful shutdown so rolling updates don't drop in-flight requests
  process.on('SIGTERM', () => {
    console.log('SIGTERM received, shutting down');
    server.close(() => process.exit(0));
  });
}

module.exports = server;
