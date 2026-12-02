// Load the shared development file when running from the repository.
// Container and CI environments can supply the same settings directly.
const { existsSync } = require('node:fs');
const { resolve } = require('node:path');

const file = resolve(__dirname, '../../.env');
if (existsSync(file)) process.loadEnvFile(file);

const env = process.env;
if (!env.DATABASE_URL && env.POSTGRES_USER && env.POSTGRES_PASSWORD && env.POSTGRES_DB) {
  const host = env.POSTGRES_HOST || '127.0.0.1';
  const port = env.POSTGRES_PORT || '5432';
  const user = encodeURIComponent(env.POSTGRES_USER);
  const password = encodeURIComponent(env.POSTGRES_PASSWORD);
  env.DATABASE_URL = `postgresql://${user}:${password}@${host}:${port}/${encodeURIComponent(env.POSTGRES_DB)}`;
}
