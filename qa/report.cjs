const Excel = require('exceljs');
const fs = require('node:fs');
const path = require('node:path');
const dir = path.resolve(process.argv[2] || 'deliverables');
const read = name => JSON.parse(fs.readFileSync(path.join(dir,name),'utf8'));

function sheet(book,name,columns,records) {
  const tab=book.addWorksheet(name,{views:[{state:'frozen',ySplit:1}]});
  tab.columns=columns.map(([header,width])=>({header,width}));
  tab.addRows(records);
  tab.autoFilter={from:{row:1,column:1},to:{row:1,column:columns.length}};
  tab.getRow(1).height=24;
  tab.getRow(1).eachCell(cell=>{
    cell.font={color:{argb:'FFFFFFFF'},bold:true};
    cell.fill={type:'pattern',pattern:'solid',fgColor:{argb:'FF35256A'}};
    cell.alignment={vertical:'middle'};
  });
  for(let row=2; row<=tab.rowCount; row++) {
    const current=tab.getRow(row);
    if (row%2===0) current.eachCell(cell=>cell.fill={type:'pattern',pattern:'solid',fgColor:{argb:'FFF2EFFA'}});
    current.alignment={vertical:'top'};
  }
  return tab;
}
async function e2e(filename,source) {
  const cases=fs.existsSync(path.join(dir,source)) ? read(source) :
    require('./cases.cjs').map(test=>({...test,
      platform:source.startsWith('appium')?'Appium':'Selenium',status:'Blocked',
      durationMs:null,detail:'The runner produced no results. See the associated Actions job log.'}));
  if(cases.length!==305 || new Set(cases.map(c=>c.id)).size!==305) throw Error('Expected 305 distinct case IDs');
  const book=new Excel.Workbook();
  const summary=sheet(book,'Summary',[['Metric',24],['Value',55]],[
    ['Suite',cases[0].platform],['Total cases'],['Passed'],['Failed'],['Blocked'],['Not run'],
    ['Scope','300 sign-in input combinations and 5 workflow cases.'],
    ['Blocked','Execution was prevented by the environment or setup.'],
    ['Not run','Case was outside the configured execution subset.']]);
  const detail=sheet(book,'Details',[['Case ID',14],['Area',22],['Scenario',45],['Email input',30],
    ['Password input (synthetic)',27],['Expected UI feedback',65],['Status',14],['Duration (ms)',16],['Evidence / reason',70]],
    cases.map(c=>[c.id,c.area,c.title,c.email===undefined?'':JSON.stringify(c.email),
      c.password===undefined?'':JSON.stringify(c.password),c.expected.join('\n'),c.status,c.durationMs,c.detail]));
  for(const column of [4,5,6,9]) detail.getColumn(column).alignment={wrapText:true,vertical:'top'};
  detail.eachRow((row,index)=>{if(index>1) row.height=32;});
  for(const index of [3,4,5,6,7]) {
    const label=summary.getCell('A'+index).value;
    const result=index===3?cases.length:cases.filter(c=>c.status===label).length;
    summary.getCell('B'+index).value={formula:index===3?'COUNTA(Details!A2:A306)':'COUNTIF(Details!G2:G306,A'+index+')',result};
  }
  await book.xlsx.writeFile(path.join(dir,filename));
}
async function load() {
  const data=read('baseline-results.json');
  const book=new Excel.Workbook();
  const m=data.overall;
  const summary=sheet(book,'Summary',[['Metric',30],['Result',58]],[
    ['Target',data.target],['Started (UTC)',data.stamp],['Virtual users',data.users],
    ['Configured window (s)',data.seconds],['Observed elapsed (s)',data.elapsed],['Think time (ms)',data.thinkMs],
    ['Requests',m.requests],['Requests per second',m.rps],['Errors',m.errors],['Error rate',m.errors/m.requests],
    ['Average response (ms)',m.avg],['Minimum response (ms)',m.min],['Maximum response (ms)',m.max],['P95 response (ms)',m.p95],
    ['Coverage','Static web assets. Client-side flows are covered by the E2E reports.']]);
  for(const row of [6,9,12,13,14,15]) summary.getCell('B'+row).numFmt='0.00';
  summary.getCell('B11').numFmt='0.00%';
  const endpoint=sheet(book,'By endpoint',[['Route',29],['Requests',14],['RPS',14],['Errors',12],
    ['Min (ms)',12],['Avg (ms)',12],['P95 (ms)',12],['Max (ms)',12]],data.endpoints.map(e=>[e.route,e.requests,e.rps,e.errors,e.min,e.avg,e.p95,e.max]));
  for(const col of [3,5,6,7,8]) endpoint.getColumn(col).numFmt='0.00';
  sheet(book,'Requests',[['Virtual user',16],['Route',32],['Start offset (ms)',20],['Response (ms)',18],
    ['HTTP status',16],['Bytes received',18],['Error',42]],
    data.rows.map(r=>[r.user,r.route,r.offsetMs,r.ms,r.status,r.bytes,r.error]));
  await book.xlsx.writeFile(path.join(dir,'Baseline_Load_Test.xlsx'));
}

const reports = {
  appium: () => e2e('Appium_E2E_Results.xlsx','appium-results.json'),
  selenium: () => e2e('Selenium_E2E_Results.xlsx','selenium-results.json'),
  load,
};
module.exports = {sheet};
if (require.main === module) {
  const requested = process.argv[3] ? [process.argv[3]] : Object.keys(reports);
  Promise.all(requested.map(key=>reports[key]())).catch(error=>{
    console.error(error);
    process.exitCode=1;
  });
}