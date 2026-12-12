const {Builder, By, Key} = require('selenium-webdriver');
const chrome = require('selenium-webdriver/chrome');
const run = require('../../qa/runner.cjs');
const server = require('../../load-tests/server.cjs');
const assert = require('node:assert/strict');
const path = require('node:path');

async function create() {
  const options = new chrome.Options().addArguments('--headless=new','--window-size=1200,950');
  if (process.env.CHROME_BIN) options.setChromeBinaryPath(process.env.CHROME_BIN);
  const builder = new Builder().forBrowser('chrome').setChromeOptions(options);
  if (process.env.CHROMEDRIVER) builder.setChromeService(new chrome.ServiceBuilder(process.env.CHROMEDRIVER));
  const driver = await builder.build();
  const base = process.env.QA_WEB_URL || 'http://127.0.0.1:' + server.address().port;
  const locator = (label, exact) => By.xpath(
    '//*[starts-with(name(),"flt-semantics") and (' + (exact
      ? '@aria-label=' + JSON.stringify(label) + ' or normalize-space(text())=' + JSON.stringify(label)
      : 'contains(@aria-label,' + JSON.stringify(label) + ') or contains(text(),' + JSON.stringify(label) + ')') + ')]');
  async function click(label) {
    const el = await driver.wait(async()=> (await driver.findElements(locator(label,true)))[0], 4500, 'Missing control: '+label);
    await el.click();
  }
  async function expect(label) {
    await driver.wait(async()=> (await driver.findElements(locator(label,false))).length > 0, 3500, 'Missing feedback: '+label);
  }
  async function open() {
    await driver.get(base);
    const initial = await driver.wait(async()=> (await driver.findElements(By.css('flt-semantics-placeholder')))[0], 15000);
    await driver.executeScript('arguments[0].click()', initial);
    await click('Sign in or create an account');
  }
  async function fill(label,value) {
    const selector=By.css('input[aria-label="'+label+'"]');
    for (let attempt=1; attempt<=2; attempt++) {
      try {
        const field=await driver.wait(async()=> (await driver.findElements(selector))[0],3500,'Missing input: '+label);
        await field.click();
        const active=await driver.switchTo().activeElement();
        await active.sendKeys(Key.chord(Key.CONTROL,'a'),Key.BACK_SPACE);
        if (value) await active.sendKeys(value);
        await driver.wait(async()=>{
          const current=await driver.switchTo().activeElement();
          return (await current.getProperty('value')) === value;
        },1000,'Value did not settle for '+label);
        return;
      } catch(error) {
        if (attempt===2 || !/settle|stale element|not interactable/i.test(error.message)) throw error;
      }
    }
  }
  async function submit(email,password) {
    await fill('Email',email);
    await fill('Password',password);
    await click('Sign in');
  }
  try { await open(); } catch (error) { await driver.quit(); throw error; }
  return {
    async run(test) {
      switch(test.action) {
        case 'recovery': await click('Forgot password?'); break;
        case 'register': await click('Create an account'); break;
        case 'demo': await submit('demo@skillexchange.app','SkillDemo2026'); break;
        case 'assistant': await click('AI Assistant'); break;
        case 'roadmap': await click('Build a roadmap'); break;
        default: await submit(test.email,test.password);
      }
      if (!test.action) {
        const flags = test.expected.map(label=>label.startsWith('Enter a valid') ? 'Email' :
          label.startsWith('Use at least') ? 'Password' : null).filter(Boolean);
        await driver.wait(async()=>{
          for (const field of ['Email','Password']) {
            const element=await driver.findElement(By.css('input[aria-label="'+field+'"]'));
            if (((await element.getAttribute('aria-invalid')) === 'true') !== flags.includes(field)) return false;
          }
          return true;
        }, 3500, 'Sign-in field validation differed from expected result.');
        if (!flags.length) {
          await expect('Sign in');
          assert.equal(await driver.executeScript(
            'return localStorage.getItem("skill-exchange:session")'), null,
            'Unregistered credentials must not create a session.');
        }
      } else if (test.action === 'roadmap') {
        await driver.wait(()=>driver.executeScript(
          'return localStorage.getItem("skill-exchange:account:demo")?.includes(arguments[0]) ?? false',
          test.expected[0]),3500,'Roadmap was not saved after the UI request.');
      } else {
        for (const label of test.expected) await expect(label);
      }
      if (['recovery','register'].includes(test.action)) await click('Back to sign in');
    },
    recover:open,
    close:()=>driver.quit()
  };
}

(async()=>{
  if (!process.env.QA_WEB_URL) await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  try { await run('Selenium',create,process.argv[2] || path.resolve('selenium-results.json'),
    e=>/invalid session|disconnected|no such window/i.test(e.message)); }
  finally {server.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});