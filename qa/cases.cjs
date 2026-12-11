const emails = [
  ['',false], ['   ',false], ['alex',false], ['alex.example.test',false],
  ['@example.test',false], ['alex@',false], ['alex@example',false],
  ['alex@example.',false], ['alex@.test',false], ['alex@@example.test',false],
  ['al ex@example.test',false], ['alex@ex ample.test',false], ['alex@example. test',false],
  ['alex@example@test',false], ['alex@example.test@',false],
  ['a@example.test',true], ['alex+tag@example.test',true], ['alex@sub.example.test',true],
  ['ALEX@example.test',true], [' alex@example.test ',true]
];
const passwords = ['', '1', '12', '123', '1234', '12345', '123456', '1234567',
  '        ', '12345678', 'QaPass123', 'Qa Pass123', 'Qa!Pass9', 'Q'.repeat(64), 'Q'.repeat(128)];
const validation = emails.flatMap(([email, valid]) => passwords.map(password => ({
  area:'Sign-in validation', title:'Submit email and password', email, password,
  expected: [!valid && 'Enter a valid email address.', password.length < 8 && 'Use at least 8 characters.',
    valid && password.length >= 8 && 'Check your email and password.'].filter(Boolean)
})));
const flows = [
  {area:'Navigation', title:'Open password recovery', action:'recovery', expected:['Set new password']},
  {area:'Navigation', title:'Open registration', action:'register', expected:['Register']},
  {area:'Demo', title:'Sign in with the built-in demo account', action:'demo', expected:['Find a partner']},
  {area:'Demo', title:'Open the learning assistant', action:'assistant', expected:['Build a roadmap']},
  {area:'Demo', title:'Generate the first learning roadmap', action:'roadmap', expected:['Graphic Design roadmap']}
];
module.exports = [...validation, ...flows].map((test,i)=>({id:'CASE-'+String(i+1).padStart(3,'0'),...test}));
