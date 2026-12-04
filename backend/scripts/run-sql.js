const fs = require('node:fs');
const path = require('node:path');
const readline = require('node:readline');
const mysql = require('mysql2/promise');
const { loadEnvironment } = require('../src/config/env');

loadEnvironment();

const files = {
  schema: '../database/AnneBD.sql',
  'setup-local': '../database/setup-local.sql',
  ensure: '../database/ensure.sql',
  upgrade: '../database/upgrade.sql',
};

const type = process.argv[2];
const dbName = process.env.DB_NAME || 'AnneBD';
let connection;

function ask(question, fallbackMessage) {
  if (!process.stdin.isTTY) throw new Error(fallbackMessage);
  const input = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });
  return new Promise((resolve) => {
    input.question(question, (answer) => {
      input.close();
      resolve(answer);
    });
  });
}

function quotedDatabase() {
  if (dbName !== 'AnneBD') {
    throw new Error('DB_NAME debe ser AnneBD para usar la base consolidada.');
  }
  return '`AnneBD`';
}

async function rootPassword() {
  if (process.env.DB_ROOT_PASSWORD !== undefined) return process.env.DB_ROOT_PASSWORD;
  return ask(
    'Contrasena root de MySQL local: ',
    'No hay terminal interactiva: define DB_ROOT_PASSWORD en el .env.',
  );
}

function readSql(file) {
  return fs
    .readFileSync(path.resolve(__dirname, files[file]), 'utf8')
    .replaceAll('__DB_NAME__', quotedDatabase())
    .replaceAll('REEMPLAZAR_CON_DB_PASSWORD', process.env.DB_PASSWORD || '');
}

async function ensureColumns(table, columns) {
  const [rows] = await connection.execute(
    `SELECT COLUMN_NAME FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?`,
    [table],
  );
  const existing = new Set(rows.map((row) => row.COLUMN_NAME));
  for (const [name, definition] of columns) {
    if (existing.has(name)) continue;
    await connection.query(`ALTER TABLE \`${table}\` ADD COLUMN ${definition}`);
    console.log(`Columna ${table}.${name} agregada.`);
  }
}

async function ensureLegacyColumns() {
  await ensureColumns('usuarios', [
    ['nombre_completo', "nombre_completo VARCHAR(160) NOT NULL DEFAULT ''"],
  ]);
  await ensureColumns('servicios', [
    ['categoria', "categoria VARCHAR(20) NOT NULL DEFAULT 'manicura'"],
    ['grupo', "grupo VARCHAR(60) NOT NULL DEFAULT 'Manicura'"],
    ['descripcion', 'descripcion VARCHAR(255) NULL'],
    ['orden', 'orden INT NOT NULL DEFAULT 0'],
  ]);
}

async function applySchema() {
  const contents = readSql('schema');
  const seedStart = contents.search(/^[\t ]*INSERT\s+INTO\s+servicios\b/im);
  if (seedStart < 0) {
    throw new Error('AnneBD.sql no contiene los datos iniciales de servicios.');
  }
  const schema = contents.slice(0, seedStart);
  const seed = contents.slice(seedStart);
  await connection.query(schema);
  await ensureLegacyColumns();
  await connection.query(seed);
  await connection.query(readSql('ensure'));
}

async function main() {
  if (!['setup', 'schema', 'setup-local', 'upgrade', 'reset'].includes(type)) {
    throw new Error(
      'Uso: npm run db:setup | db:schema | db:upgrade | db:reset',
    );
  }
  const database = quotedDatabase();

  if (type === 'reset') {
    const answer = process.argv[3] === '--yes'
      ? dbName
      : await ask(
        `Esto borra la base ${dbName} con todas sus filas. Escribe "${dbName}" para continuar: `,
        'No hay terminal interactiva: confirma con npm run db:reset -- --yes',
      );
    if (answer.trim() !== dbName) throw new Error('Cancelado: no se borro nada.');
  }

  connection = await mysql.createConnection({
    host: process.env.DB_HOST || '127.0.0.1',
    port: Number(process.env.DB_PORT || 3306),
    user: 'root',
    password: await rootPassword(),
    multipleStatements: true,
  });

  if (type === 'reset') {
    await connection.query(`DROP DATABASE IF EXISTS ${database}`);
  }
  await connection.query(
    `CREATE DATABASE IF NOT EXISTS ${database} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`,
  );
  await connection.query(`USE ${database}`);

  if (type === 'schema' || type === 'reset' || type === 'setup') {
    await applySchema();
    if (type === 'setup') await connection.query(readSql('setup-local'));
  } else if (type === 'setup-local') {
    await connection.query(readSql('setup-local'));
  } else if (type === 'upgrade') {
    await ensureLegacyColumns();
    await connection.query(readSql('ensure'));
    await connection.query(readSql('upgrade'));
  }

  await connection.end();
  console.log(`Ejecutado en la base ${dbName}.`);
}

main().catch(async (error) => {
  console.error(error.message);
  process.exitCode = 1;
  if (connection) await connection.end().catch(() => {});
});
