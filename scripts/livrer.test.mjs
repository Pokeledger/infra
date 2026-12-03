// Essai de deploy/ovh/livrer.sh avec de faux dépôts, un faux docker et un faux deployer.sh.
// Lancer : node --test scripts/livrer.test.mjs
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const INFRA = join(dirname(fileURLToPath(import.meta.url)), '..');
const SERVICES = ['catalog-sync', 'core-api', 'auth'];

function ecrire(chemin, texte, executable = false) {
  mkdirSync(dirname(chemin), { recursive: true });
  writeFileSync(chemin, texte);
  if (executable) chmodSync(chemin, 0o755);
}

function git(dossier, ...args) {
  execFileSync('git', ['-C', dossier, '-c', 'user.name=essai', '-c', 'user.email=essai@exemple.test', ...args], { stdio: 'pipe' });
}

// Faux dépôts (branche main étiquetée v2.0.0), faux serveur en v1.0.0, faux docker qui note ses appels.
function monter({ etiquette = true, echecDe = '', configInvalide = false } = {}) {
  const racine = mkdtempSync(join(tmpdir(), 'livrer-'));
  const depots = join(racine, 'depots');
  const serveur = join(racine, 'serveur');
  const journal = join(racine, 'journal');
  for (const s of SERVICES) {
    const depot = join(depots, `pokeledger-${s}.git`);
    ecrire(join(depot, 'version.txt'), 'nouveau\n');
    execFileSync('git', ['init', '-q', '-b', 'main', depot]);
    git(depot, 'add', '.');
    git(depot, 'commit', '-qm', 'release');
    if (etiquette) git(depot, 'tag', '-a', 'v2.0.0', '-m', 'Release 2.0.0');
    ecrire(join(serveur, 'services', `pokeledger-${s}`, 'version.txt'), 'ancien\n');
  }
  ecrire(join(serveur, 'DEPLOYED_VERSIONS'), 'infra v1.0.0\nauth v1.0.0\ncore-api v1.0.0\ncatalog-sync v1.0.0\n');
  ecrire(join(serveur, 'docker-compose.yml'), 'ancien compose\n');
  ecrire(join(serveur, 'caddy', 'Caddyfile'), 'ancien caddy\n');
  ecrire(join(racine, 'bin', 'docker'), `#!/bin/sh\necho "docker $*" >> "${journal}"\n${configInvalide ? 'case "$*" in "compose config"*) exit 1 ;; esac\n' : ''}exit 0\n`, true);
  const faux = join(racine, 'faux-deployer.sh');
  ecrire(faux, `#!/bin/sh\necho "deployer $1 $2" >> "${journal}"\n[ "$1" = "${echecDe}" ] && exit 1\nsed -i.x "s/^$1 .*/$1 $2/" DEPLOYED_VERSIONS\n`, true);
  const lancer = (env = {}) => spawnSync('bash', [join(INFRA, 'deploy/ovh/livrer.sh')], {
    encoding: 'utf8',
    env: {
      ...process.env, PATH: `${join(racine, 'bin')}:${process.env.PATH}`, DEST: serveur, DEPOTS: depots, SUDO: '',
      DEPLOYEUR: faux, SAUVEGARDE: 'echo sauvegarde-faite', VERSION_INFRA: 'v2.0.0', BITBUCKET_BRANCH: 'main', ...env,
    },
  });
  const lire = (...p) => readFileSync(join(serveur, ...p), 'utf8');
  const appels = () => (existsSync(journal) ? readFileSync(journal, 'utf8') : '');
  return { lancer, lire, appels, serveur };
}

test('déploie les nouvelles versions dans l’ordre et note la version de infra', () => {
  const m = monter();
  const r = m.lancer();
  assert.equal(r.status, 0, r.stdout + r.stderr);
  const ordre = m.appels().split('\n').filter((l) => l.startsWith('deployer'));
  assert.deepEqual(ordre, ['deployer catalog-sync v2.0.0', 'deployer core-api v2.0.0', 'deployer auth v2.0.0']);
  assert.equal(m.lire('services', 'pokeledger-auth', 'version.txt'), 'nouveau\n');
  assert.match(m.lire('DEPLOYED_VERSIONS'), /^infra v2\.0\.0$/m);
  assert.match(r.stdout, /sauvegarde-faite/);
});

test('ne redéploie pas un service déjà à la bonne version', () => {
  const m = monter();
  m.lancer();
  const avant = m.appels().split('deployer').length;
  const r = m.lancer();
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(m.appels().split('deployer').length, avant);
});

test('si un déploiement échoue : ancien code remis et suite annulée', () => {
  const m = monter({ echecDe: 'core-api' });
  const r = m.lancer();
  assert.notEqual(r.status, 0);
  assert.equal(m.lire('services', 'pokeledger-core-api', 'version.txt'), 'ancien\n');
  assert.doesNotMatch(m.appels(), /deployer auth/);
});

test('main sans étiquette : rien ne change sur le serveur', () => {
  const m = monter({ etiquette: false });
  const r = m.lancer();
  assert.notEqual(r.status, 0);
  assert.equal(m.lire('docker-compose.yml'), 'ancien compose\n');
  assert.equal(m.appels(), '');
});

test('réglages invalides : anciens fichiers remis, aucun déploiement', () => {
  const m = monter({ configInvalide: true });
  const r = m.lancer();
  assert.notEqual(r.status, 0);
  assert.equal(m.lire('docker-compose.yml'), 'ancien compose\n');
  assert.equal(m.lire('caddy', 'Caddyfile'), 'ancien caddy\n');
  assert.doesNotMatch(m.appels(), /deployer| up /);
});

test('refuse de tourner hors de main', () => {
  const m = monter();
  const r = m.lancer({ BITBUCKET_BRANCH: 'autre' });
  assert.notEqual(r.status, 0);
  assert.equal(m.appels(), '');
});

test('rien de nouveau : ni sauvegarde ni redémarrage', () => {
  const m = monter();
  m.lancer();
  const avant = m.appels();
  const r = m.lancer({ MODE: 'auto' });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /rien de nouveau/);
  assert.doesNotMatch(r.stdout, /sauvegarde-faite/);
  assert.equal(m.appels(), avant);
});

test('automatique : main sans étiquette, on attend sans rien toucher ni échouer', () => {
  const m = monter({ etiquette: false });
  const r = m.lancer({ MODE: 'auto' });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /j’attends/);
  assert.equal(m.appels(), '');
});

test('automatique : une version qui a échoué n’est pas retentée toute seule', () => {
  const m = monter({ echecDe: 'core-api' });
  m.lancer({ MODE: 'auto' });
  const essais = () => m.appels().split('deployer core-api').length - 1;
  assert.equal(essais(), 1);
  const r = m.lancer({ MODE: 'auto' });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.match(r.stdout, /a déjà échoué/);
  assert.equal(essais(), 1);
  m.lancer(); // le bouton, lui, réessaie
  assert.equal(essais(), 2);
});
