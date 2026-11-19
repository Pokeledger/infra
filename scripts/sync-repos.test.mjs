import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, copyFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import test from 'node:test';

test('synchronise les anciennes URL SSH sans modifier les remotes', () => {
  const root = mkdtempSync(join(tmpdir(), 'pokeledger-sync-'));
  const run = (command, args, options = {}) => execFileSync(command, args, {
    stdio: 'pipe', ...options,
  }).toString().trim();

  try {
    const remote = join(root, 'remote.git');
    const seed = join(root, 'seed');
    run('git', ['init', '--bare', remote]);
    run('git', ['init', '-b', 'develop', seed]);
    run('git', ['-C', seed, 'config', 'user.name', 'Test']);
    run('git', ['-C', seed, 'config', 'user.email', 'test@example.test']);
    writeFileSync(join(seed, 'file'), 'initial\n');
    run('git', ['-C', seed, 'add', 'file']);
    run('git', ['-C', seed, 'commit', '-m', 'initial']);
    run('git', ['-C', seed, 'push', remote, 'develop']);

    mkdirSync(join(root, 'scripts'));
    mkdirSync(join(root, 'services'));
    copyFileSync(resolve('scripts/sync-repos.sh'), join(root, 'scripts/sync-repos.sh'));
    const oldUrls = [
      'git@bitbucket.org:workspace/first.git',
      'ssh://git@bitbucket.org/workspace/second.git',
    ];
    for (const [index, url] of oldUrls.entries()) {
      const dir = join(root, 'services', `existing${index}`);
      run('git', ['clone', '-b', 'develop', remote, dir]);
      run('git', ['-C', dir, 'remote', 'set-url', 'origin', url]);
    }
    writeFileSync(join(seed, 'file'), 'updated\n');
    run('git', ['-C', seed, 'commit', '-am', 'update']);
    run('git', ['-C', seed, 'push', remote, 'develop']);
    writeFileSync(join(root, 'repos.txt'), [
      ...oldUrls.map((url, index) => `existing${index} ${url} develop`),
      'new git@ssh.bitbucket.org:workspace/new.git develop',
      `local ${remote} develop`,
      '',
    ].join('\n'));
    const ssh = join(root, 'ssh');
    const log = join(root, 'ssh.log');
    writeFileSync(ssh, `#!/bin/bash
printf '%s\\n' "$*" >> "$SSH_LOG"
[[ "$*" == *git@ssh.bitbucket.org* ]] || exit 1
exec git-upload-pack "$TEST_REMOTE"
`, { mode: 0o755 });
    const env = {
      ...process.env, GIT_SSH_COMMAND: ssh, GIT_SSH_VARIANT: 'ssh',
      GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1',
      SSH_LOG: log, TEST_REMOTE: remote,
    };
    const result = spawnSync('bash', [join(root, 'scripts/sync-repos.sh')], {
      encoding: 'utf8', env,
    });
    assert.equal(result.status, 0, result.stderr);
    assert.doesNotMatch(result.stdout, /⚠/);
    assert.equal(readFileSync(join(root, 'services/new/file'), 'utf8'), 'updated\n');
    assert.equal(readFileSync(join(root, 'services/local/file'), 'utf8'), 'updated\n');
    for (const [index, url] of oldUrls.entries()) {
      assert.equal(readFileSync(join(root, 'services', `existing${index}`, 'file'), 'utf8'), 'updated\n');
      assert.equal(run('git', ['-C', join(root, 'services', `existing${index}`),
        'config', '--get', 'remote.origin.url']), url);
    }
    assert.match(readFileSync(log, 'utf8'), /git@ssh\.bitbucket\.org/);
    assert.doesNotMatch(readFileSync(log, 'utf8'), /git@bitbucket\.org/);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});
