const {WebDriver, By, Capabilities} = require('selenium-webdriver');
const {Executor,HttpClient} = require('selenium-webdriver/http');
const {existsSync} = require('node:fs');
const path = require('node:path');
const run = require('../../qa/runner.cjs');

async function create() {
  const app = path.resolve(process.env.QA_APK || path.join(__dirname,'../../public/SkillExchangeAI.apk'));
  if (!existsSync(app)) throw Error('APK not found: '+app);
  const caps = new Capabilities({
    platformName:'Android','appium:automationName':'UiAutomator2','appium:deviceName':'Android QA',
    'appium:app':app,'appium:appPackage':'com.skillexchange.ai','appium:appActivity':'.MainActivity',
    'appium:noReset':false,'appium:newCommandTimeout':120,
    'appium:settings[waitForIdleTimeout]':100,
    ...(process.env.ANDROID_SERIAL ? {'appium:udid':process.env.ANDROID_SERIAL} : {})
  });
  const driver = await WebDriver.createSession(new Executor(new HttpClient(process.env.APPIUM_URL || 'http://127.0.0.1:4723')),caps);
  const find = async (selector,description, timeout=5000) => driver.wait(async()=> (await driver.findElements(selector))[0], timeout, 'Missing '+description);
  async function click(label, timeout) {
    const quoted=JSON.stringify(label);
    const el=await find(By.xpath('//*[@text='+quoted+' or @content-desc='+quoted+' or starts-with(@content-desc,'+quoted+')]'),label,timeout);
    await el.click();
  }
  async function expect(label) {
    const quoted=JSON.stringify(label);
    await find(By.xpath('//*[contains(@text,'+quoted+') or contains(@content-desc,'+quoted+')]'),label,timeout);
  }
  async function submit(email,password) {
    for (const [index,value] of [email,password].entries()) {
      const field = await find(By.xpath('(//android.widget.EditText)['+(index+1)+']'),'sign-in input '+(index+1));
      await field.click();
      await field.clear();
      if (value) await field.sendKeys(value);
    }
    try { await driver.executeScript('mobile: hideKeyboard',{}); } catch(error) {
      if (!/keyboard/i.test(error.message)) throw error;
    }
    await click('Sign in');
  }
  try {
    await click('Sign in or create an account', 15000);
  } catch(error) {
    try {
      const xml=await driver.getPageSource();
      const labels=[...xml.matchAll(/(?:text|content-desc)="([^"]+)"/g)].map(item=>item[1]);
      console.error('Visible startup labels:',labels.slice(0,24).join(' | '));
    } finally {
      await driver.quit();
    }
    throw error;
  }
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
      for (const label of test.expected) await expect(label);
      if (['recovery','register'].includes(test.action)) await click('Back to sign in');
    },
    recover:async()=>{},
    close:()=>driver.quit()
  };
}
run('Appium',create,process.argv[2] || path.resolve('appium-results.json'),
  error=>/session|device offline|connection refused|socket hang/i.test(error.message))
  .catch(error=>{console.error(error);process.exitCode=1;});