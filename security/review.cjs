const fs = require('node:fs');
const Excel = require('exceljs');
const {sheet} = require('../qa/report.cjs');
const server = require('../load-tests/server.cjs');

const out = 'Vulnerability Test Results';
const read = name => {
  try { return JSON.parse(fs.readFileSync('.security-scan/'+name+'.json','utf8')); }
  catch { return null; }
};
const exit = name => {
  try { return Number(fs.readFileSync('.security-scan/'+name+'.exit','utf8')); }
  catch { return null; }
};
const asset = fs.existsSync('public/index.html');
const firebase = fs.existsSync('firebase/firestore.rules');
const stacks = [
  firebase && 'Firebase managed services (Firestore, Storage, Identity Toolkit)',
  fs.existsSync('pubspec.yaml') && 'Dart / Flutter',
  ['package.json','qa-tools/package-lock.json'].some(fs.existsSync) && 'Node.js tooling',
  ['pyproject.toml','requirements.txt'].some(fs.existsSync) && 'Python manifest',
  ['pom.xml','build.gradle'].some(fs.existsSync) && 'JVM manifest',
  fs.existsSync('go.mod') && 'Go manifest',
  fs.existsSync('composer.json') && 'PHP manifest',
  fs.existsSync('Cargo.toml') && 'Rust manifest',
  fs.readdirSync('.').some(name=>name.endsWith('.csproj')) && '.NET manifest'
].filter(Boolean);
const inventory = firebase ? [
  ['Identity Toolkit /v1/accounts:{signUp,signInWithPassword,sendOobCode}','POST','No','Public Firebase client','lib/data.dart'],
  ['Secure Token /v1/token','POST','Refresh token','Token owner','lib/data.dart'],
  ['Firestore /documents/profiles/{uid}','GET','Yes','Signed-in users','firebase/firestore.rules'],
  ['Firestore /documents/profiles/{uid}','PATCH','Yes','Owner','firebase/firestore.rules'],
  ['Firestore /documents/{exchanges,messages}/{id}','GET','Yes','Participants','firebase/firestore.rules'],
  ['Firestore /documents/{exchanges,messages,reviews}/{id}','PATCH','Yes','Owner, eligible participant or sender per collection','firebase/firestore.rules'],
  ['Firestore /documents:runQuery','POST','Yes','Visible profiles, participants, or signed-in review readers','firebase/firestore.rules'],
  ['Cloud Storage /v0/b/{bucket}/o','POST','Yes','Avatar owner','firebase/storage.rules'],
  ['Cloud Storage /v0/b/{bucket}/o/{path}','GET','Yes','Signed-in users','firebase/storage.rules'],
  ['Configured HTTPS assistant endpoint','POST','Firebase Bearer token','Defined by external service','lib/state.dart'],
] : [];
if(asset) inventory.push(['/, /version.json, /assets/*, /SkillExchangeAI.apk','GET','No','Public','public/; vercel.json']);
const findings = firebase ? [
  ['High','Profile access','firebase/firestore.rules','profiles/{uid}','The single-document read rule checks sign-in only, even for hidden profiles.','A hidden profile may be disclosed to another authenticated account.','Enforce visibility or an explicit relationship for document reads. Test rules with separate fixture accounts.'],
  ['Medium','Client-controlled progress','firebase/firestore.rules','profiles/{uid}','Profile owners can submit their own completed count and matching XP.','Progress and leaderboard data can become unreliable.','Make progress server-authored from authorized exchange transitions.'],
  ['Medium','Browser credential storage','lib/device_store_web.dart; lib/state.dart','Local demo account','The browser stores demo account material and session state in localStorage.','Scripts running on this origin can access demo data; copied password digests can be guessed offline.','Keep demo credentials distinct from real accounts and use managed auth for real users. Minimize persisted data.'],
  ['Medium','Avatar privacy','firebase/storage.rules','avatars/{uid}','Avatar reads require sign-in but do not check profile visibility.','Hidden-profile avatars can be visible across accounts.','Use owner or relationship-based access where the profile is private.'],
  ['Low','Unvalidated skill values','firebase/firestore.rules','profiles/{uid}','Rules constrain map sizes without validating each nested proficiency value.','Unexpected data types may degrade matching or client rendering.','Validate an allowlisted skills schema or use a write service with typed validation.']
] : [];
if (asset && fs.existsSync('vercel.json') && !fs.readFileSync('vercel.json','utf8').includes('Content-Security-Policy')) {
  findings.push(['Medium','Browser response hardening','vercel.json','/','Deployment configuration lacks an explicit CSP.','A future script injection flaw would have fewer browser-side constraints.','Test a least-privilege CSP with Flutter Web and roll it out in report-only mode first.']);
}
const normal = value => {
  const s = String(value).toLowerCase();
  return ({critical:'Critical',high:'High',medium:'Medium',moderate:'Medium',low:'Low',warning:'Medium',error:'High',info:'Low'})[s] || 'Unrated';
};
function table(headers, rows) {
  const cell = value => String(value ?? '').replaceAll('|','\\|').replace(/[\r\n]+/g,' ').replaceAll('<','&lt;');
  return [headers, headers.map(()=> '---'), ...rows].map(row=>'| '+row.map(cell).join(' | ')+' |').join('\n');
}
async function passive() {
  if (!asset) return [['Static frontend','Skipped','No local public/index.html.']];
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  try {
    const base='http://127.0.0.1:'+server.address().port;
    const rows=[];
    for (const route of ['/', '/version.json']) {
      const response=await fetch(base+route,{signal:AbortSignal.timeout(5000),redirect:'manual'});
      await response.arrayBuffer();
      const observed=['content-security-policy','x-content-type-options','referrer-policy','access-control-allow-origin']
        .map(header=>header+': '+(response.headers.get(header) ?? 'absent')).join('; ');
      rows.push([route,String(response.status),observed]);
    }
    return rows;
  } finally {server.close();}
}
async function main() {
  fs.mkdirSync(out,{recursive:true});
  const semgrep=read('semgrep'), trivy=read('trivy'), gitleaks=read('gitleaks'), npm=read('npm');
  for(const item of semgrep?.results ?? []) {
    findings.push([normal(item.extra?.severity),item.check_id,item.path+':'+item.start?.line,'',
      item.extra?.message,'Automated lead requiring source review.','Review rule evidence and remediate if confirmed.']);
  }
  for(const item of Array.isArray(gitleaks)?gitleaks:[]) {
    findings.push(['High','Potential credential in Git history',item.File+':'+item.StartLine,'',
      item.RuleID,'A detected value may grant unintended access if active.','Verify privately, revoke affected credentials, and rotate secrets.']);
  }
  const deps = [];
  for(const target of trivy?.Results ?? []) for(const item of target.Vulnerabilities ?? []) {
    deps.push([normal(item.Severity), item.PkgName,item.InstalledVersion,item.VulnerabilityID,item.FixedVersion ?? '',target.Target]);
  }
  for(const [name,item] of Object.entries(npm?.vulnerabilities ?? {})) for(const advisory of item.via) {
    if(typeof advisory==='object' && !deps.some(row=>row[1]===name && [advisory.url,advisory.url?.split('/').at(-1)].includes(row[3]))) {
      deps.push([normal(advisory.severity),name,advisory.range,advisory.url,
        item.fixAvailable?.version ?? (item.fixAvailable ? 'Update per npm audit' : 'No automatic fix'),'qa-tools/package-lock.json']);
    }
  }
  const coverage = [
    ['Semgrep',semgrep && exit('semgrep')===0 && !semgrep.errors?.length?'Completed':'Unavailable or incomplete',exit('semgrep')],
    ['Trivy',trivy && exit('trivy')===0?'Completed':'Unavailable or incomplete',exit('trivy')],
    ['Gitleaks',Array.isArray(gitleaks) && [0,1].includes(exit('gitleaks'))?'Completed; redacted':'Unavailable or incomplete',exit('gitleaks')],
    ['Dependency review (npm audit)',npm?.vulnerabilities && [0,1].includes(exit('npm'))?'Completed':'Unavailable or incomplete',exit('npm')],
    ['OWASP Dependency-Check','Not applicable to the current managed backend; no server build manifest present.',''],
    ['Live backend API','Skipped; no configured backend and authorized fixture accounts supplied.','']
  ];
  const passiveRows=await passive().catch(error=>[['Local static frontend','Unavailable',error.message]]);
  const totals = Object.fromEntries(['Critical','High','Medium','Low','Unrated'].map(level=>[
    level,findings.filter(row=>row[0]===level).length+deps.filter(row=>row[0]===level).length]));
  const score=Math.max(0,100-totals.Critical*25-totals.High*12-totals.Medium*5-totals.Low*2);
  const summary='# Executive Summary\n\n## Total Findings\n\n'+Object.entries(totals).map(([key,value])=>'- '+key+': '+value).join('\n')+
    '\n\n## Most Critical Risks\n\n'+[...findings.map(row=>[row[0],row[1],row[2]]),...deps]
      .sort((a,b)=>Object.keys(totals).indexOf(a[0])-Object.keys(totals).indexOf(b[0]))
      .slice(0,3).map((row,index)=>(index+1)+'. '+row[0]+' - '+row[1]+' ('+row[2]+')').join('\n')+
    '\n\n## Overall Security Score\n\n'+score+'/100 (coverage-limited estimate; Critical subtracts 25, High 12, Medium 5, Low 2). Scanner findings are triage leads. See dependency-report.md for coverage.\n';
  const findingHeaders=['Severity','Type','File path','Endpoint','Description','Scenario and impact','Recommended fix'];
  const endpointHeaders=['Endpoint','HTTP method','Auth required','Expected roles','Controller or rule'];
  const depHeaders=['Severity','Package','Installed version or affected range','Advisory','Fix','Manifest'];
  const backend = firebase
    ? 'No custom application server was found. The Flutter client uses Firebase REST services for identity, authorization, database, and avatar storage. Firebase Security Rules act as the management-side authorization layer. Firestore is used directly without an ORM, with SQLite for Android demo data and browser-local storage for the web demo. The browser deploy is static. No project OpenAPI/GraphQL schema or application-server middleware was found. Firebase refresh and ID tokens are handled in the Dart client for online mode. An optional external HTTPS assistant receives a bearer token. Cloud rules and provider behavior were reviewed from source only.'
    : 'Manifest signals are reported above. Verify runtime routes, authorization, middleware, uploads, and session handling for any backend added later.';
  fs.writeFileSync(out+'/security-review.md','# Security review\n\n## Backend inventory\n\nDetected: '+(stacks.join(', ')||'No known manifest')+'.\n\n'+backend+
    '\n\n## Source findings\n\n'+table(findingHeaders,findings)+'\n\n## API inventory\n\n'+table(endpointHeaders,inventory)+
    '\n\n## Passive local checks\n\n'+table(['Route','HTTP result','Observed headers'],passiveRows)+
    '\n\nThe loopback server does not apply Vercel headers. Live access-control, JWT, cross-account, injection, rate-limit and upload checks were outside the read-only coverage of this run.\n');
  fs.writeFileSync(out+'/executive-summary.md',summary);
  fs.writeFileSync(out+'/dependency-report.md','# Dependency and scanner results\n\n'+table(['Tool','Coverage','Exit code'],coverage)+
    '\n\n'+table(depHeaders,deps)+'\n\nEmpty results cannot establish absence of vulnerabilities when a scan is unavailable or the package format is unsupported. External services and compiled APK dependencies are outside this inventory.\n');
  const widths = (headers,values) => headers.map((header,i)=>[header,values[i]]);
  for(const file of ['findings.xlsx','endpoint-inventory.xlsx']) {
    const book=new Excel.Workbook();
    const detail=sheet(book,'Security Findings',widths(findingHeaders,[13,31,30,26,59,56,56]),findings);
    const api=sheet(book,'Endpoint Inventory',widths(endpointHeaders,[72,17,18,42,33]),inventory);
    const dependency=sheet(book,'Dependency Vulnerabilities',widths(depHeaders,[14,40,29,63,34,34]),deps);
    for(const tab of [detail,api,dependency]) tab.eachRow((row,index)=>{if(index>1){row.height=52; row.alignment={wrapText:true,vertical:'top'};}});
    sheet(book,'Risk Summary',[['Metric',36],['Value',65]],[
      ...Object.entries(totals),['Score (coverage-limited)',score],['Detected technology',stacks.join(', ')],
      ...coverage.map(([name,status])=>[name,status])
    ]);
    await book.xlsx.writeFile(out+'/'+file);
  }
  if(process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY,summary+'\n'+table(['Tool','Coverage','Exit code'],coverage)+'\n');
  console.log(JSON.stringify({totals,score,coverage}));
  if(totals.Critical) process.exitCode=1;
}
main().catch(error=>{console.error(error);process.exitCode=1;});