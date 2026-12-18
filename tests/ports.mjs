import {readFileSync} from 'node:fs';
const config=JSON.parse(readFileSync(new URL('../config/ports.json',import.meta.url),'utf8'));
export const ports=config.tests;
export function testPort(value,fallback){
  const port=Number(value??fallback);
  if(!Number.isInteger(port)||port<config.reservedRange.start||port>config.reservedRange.end)throw Error('Test port must stay in Gandr range 5575–5599');
  return port;
}
