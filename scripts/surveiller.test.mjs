// Essai de deploy/ovh/surveiller.py. Lancer : node --test scripts/surveiller.test.mjs
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const SCRIPT = join(dirname(fileURLToPath(import.meta.url)), '..', 'deploy/ovh/surveiller.py');

test('les demandes d’essai partent à plusieurs : un service lent ne bloque pas la surveillance', async () => {
  let recues = 0;
  const serveur = createServer((demande, reponse) => {
    recues += 1;
    setTimeout(() => reponse.end('ok'), 300);
  }).listen(0, '127.0.0.1');
  await once(serveur, 'listening');
  const debut = Date.now();
  const processus = spawn('python3', [SCRIPT, 'essais', '40', 'A', `http://127.0.0.1:${serveur.address().port}/`]);
  const [code] = await once(processus, 'exit');
  const duree = Date.now() - debut;
  serveur.close();
  assert.equal(code, 0);
  assert.equal(recues, 40);
  assert.ok(duree < 6000, `trop lent : ${duree} ms`); // une par une, il faudrait au moins 12 s
});
