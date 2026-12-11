const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../public');
const files = new Map();
const types = {'.html':'text/html; charset=utf-8','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json'};
const server = http.createServer((req,res) => {
  const key = new URL(req.url, 'http://localhost').pathname;
  const file = path.resolve(root, '.' + (key === '/' ? '/index.html' : key));
  if (!file.startsWith(root + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) {
    res.writeHead(404).end(); return;
  }
  if (!files.has(file)) files.set(file, fs.readFileSync(file));
  res.writeHead(200, {'Content-Type': types[path.extname(file)] ?? 'application/octet-stream'});
  res.end(files.get(file));
});
module.exports = server;
if (require.main === module) server.listen(Number(process.env.PORT || 8280), '127.0.0.1');
