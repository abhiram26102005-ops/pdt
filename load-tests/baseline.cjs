const fs = require('node:fs');
const path = require('node:path');
const { setTimeout: sleep } = require('node:timers/promises');
const server = require('./server.cjs');

const users = 100;
const seconds = 60;
const thinkMs = 500;
const routes = ['/', '/flutter_bootstrap.js', '/main.dart.js', '/version.json'];
const agent = new (require('node:http').Agent)({keepAlive: true, maxSockets: users});
const rows = [];
const stamp = new Date().toISOString();
let start;
async function worker(user, url) {
  for (let i = 0; performance.now() < start + seconds * 1000; i++) {
    const route = routes[(user + i) % routes.length];
    const from = performance.now();
    const result = await new Promise(resolve => {
      const req = require('node:http').get(url + route, {agent, signal: AbortSignal.timeout(5000)}, res => {
        let bytes = 0;
        res.on('data', chunk => bytes += chunk.length);
        res.on('end', () => resolve([res.statusCode, bytes, '']));
        res.on('error', error => resolve([0,bytes,error.message]));
      });
      req.on('error', error => resolve([0,0,error.message]));
    });
    rows.push({user, route, offsetMs: +(from-start).toFixed(2), ms: +(performance.now()-from).toFixed(2), status: result[0], bytes: result[1], error: result[2]});
    await sleep(Math.max(0, Math.min(thinkMs, start + seconds * 1000 - performance.now())));
  }
}
function metrics(records, duration) {
  const times = records.map(r => r.ms).sort((a,b)=>a-b);
  return {requests:times.length,rps:times.length/duration,errors:records.filter(r=>r.status!==200 || !r.bytes).length,
    min:times[0],avg:times.reduce((a,b)=>a+b,0)/times.length,max:times.at(-1),
    p95:times[Math.ceil(times.length*.95)-1]};
}
server.listen(0, '127.0.0.1', async () => {
  const url = 'http://127.0.0.1:' + server.address().port;
  start = performance.now();
  await Promise.all(Array.from({length:users}, (_,i)=>worker(i+1,url)));
  const elapsed=(performance.now()-start)/1000;
  const output = {stamp,users,seconds,thinkMs,elapsed,target:'Local cached static server, full response body',overall:metrics(rows,elapsed),
    endpoints:routes.map(route=>({route,...metrics(rows.filter(r=>r.route===route),elapsed)})),rows};
  const file=process.argv[2] || path.resolve(__dirname,'baseline-results.json');
  fs.writeFileSync(file,JSON.stringify(output));
  console.log(JSON.stringify(output.overall));
  agent.destroy(); server.close();
});
