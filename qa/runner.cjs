const fs = require('node:fs');
const cases = require('./cases.cjs');

module.exports = async function run(platform, create, output, isUnavailable) {
  const results = cases.map(test => ({...test,platform,status:'Not run',durationMs:null,detail:'Execution did not reach this case.'}));
  const save = () => fs.writeFileSync(output, JSON.stringify(results,null,2));
  const limit = Number(process.env.QA_LIMIT || 300);
  if (!Number.isInteger(limit) || limit < 0 || limit > 300) throw new Error('QA_LIMIT must be 0–300');
  const selected = new Set(Array.from({length:limit}, (_,i)=>1+Math.floor(i*300/limit)));
  if (process.env.QA_RESUME === '1' && fs.existsSync(output)) {
    const previous = new Map(JSON.parse(fs.readFileSync(output,'utf8')).map(test=>[test.id,test]));
    for (const test of results) {
      const old = previous.get(test.id);
      if (old?.platform === platform && old.status === 'Passed' &&
          JSON.stringify(old.expected) === JSON.stringify(test.expected) &&
          old.email === test.email && old.password === test.password && old.action === test.action) {
        Object.assign(test, old);
      }
    }
  }
  for (const test of results) {
    if (test.status !== 'Passed' && !test.action && !selected.has(+test.id.slice(5))) {
      test.detail = 'Excluded by QA_LIMIT for this run.';
    }
  }
  save();
  let driver;
  try {
    driver = await create();
    for (const test of results) {
      if (test.status === 'Passed' || test.detail.startsWith('Excluded')) continue;
      const start = performance.now();
      try {
        await driver.run(test);
        test.status = 'Passed';
        test.detail = 'Expected UI feedback observed.';
      } catch (error) {
        test.status = isUnavailable(error) ? 'Blocked' : 'Failed';
        test.detail = error.message.split('\n')[0];
      }
      test.durationMs = Math.round(performance.now()-start);
      save();
      if (test.status === 'Blocked') throw Error(test.detail);
      if (test.status === 'Failed') await driver.recover();
    }
  } catch(error) {
    for (const test of results.filter(test => test.status === 'Not run' && test.detail.startsWith('Execution'))) {
      test.status = 'Blocked'; test.detail = error.message.split('\n')[0];
    }
  } finally {
    try { await driver?.close(); } finally { save(); }
  }
  const counts = Object.groupBy(results,r=>r.status);
  console.log(platform, Object.fromEntries(Object.entries(counts).map(([key,rows])=>[key,rows.length])));
  if (counts.Failed || counts.Blocked) process.exitCode = 1;
};