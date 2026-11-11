import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import test from 'node:test';

async function runAuth(input, handler) {
  const requests = [];
  const server = createServer((req, res) => {
    let body = '';
    req.setEncoding('utf8');
    req.on('data', chunk => { body += chunk; });
    req.on('end', () => {
      requests.push({ path: req.url, body: JSON.parse(body) });
      handler(req, res);
    });
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  try {
    const result = await new Promise((resolve, reject) => {
      const child = spawn('bash', ['-c', `
        TOKEN=old-token
        if source scripts/auth.sh; then status=0; else status=$?; fi
        if [[ \${TOKEN:-} == test-token ]]; then echo TOKEN_OK; fi
        if [[ -z \${TOKEN:-} ]]; then echo TOKEN_EMPTY; fi
        exit "$status"
      `], {
        env: { ...process.env, AUTH_URL: `http://127.0.0.1:${server.address().port}` },
      });
      let output = '';
      child.stdout.on('data', data => { output += data; });
      child.stderr.on('data', data => { output += data; });
      child.on('error', reject);
      child.on('close', code => resolve({ code, output }));
      child.stdin.end(input);
    });
    return { ...result, requests };
  } finally {
    await new Promise(resolve => server.close(resolve));
  }
}

test('inscription puis connexion conservent le jeton sans afficher les secrets', async () => {
  const result = await runAuth('1\nutilisateur\nuser@example.test\npa"ss\\word\n', (req, res) => {
    res.writeHead(req.url.endsWith('/register') ? 201 : 200);
    res.end(req.url.endsWith('/register') ? '{}' : '{"token":"test-token"}');
  });
  assert.equal(result.code, 0);
  assert.match(result.output, /TOKEN_OK/);
  assert.doesNotMatch(result.output, /test-token|pa"ss\\word/);
  assert.deepEqual(result.requests, [
    { path: '/auth/register', body: { username: 'utilisateur', email: 'user@example.test', password: 'pa"ss\\word' } },
    { path: '/auth/login', body: { identifier: 'utilisateur', password: 'pa"ss\\word' } },
  ]);
});

test('une connexion refusée efface le précédent jeton', async () => {
  const result = await runAuth('2\nutilisateur\nincorrect\n', (req, res) => {
    res.writeHead(401);
    res.end('{}');
  });
  assert.equal(result.code, 1);
  assert.match(result.output, /HTTP 401/);
  assert.match(result.output, /TOKEN_EMPTY/);
  assert.equal(result.requests.length, 1);
});

test('une réponse sans jeton est refusée', async () => {
  const result = await runAuth('2\nutilisateur\npassword\n', (req, res) => {
    res.writeHead(200);
    res.end('{}');
  });
  assert.equal(result.code, 1);
  assert.match(result.output, /jeton absent ou malformé/);
  assert.match(result.output, /TOKEN_EMPTY/);
});
