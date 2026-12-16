// Re-exports the real worker/src/db/schema.sql via a Vite raw import so the
// test DB schema can never drift from the production schema. See setup.ts.
export { default as SCHEMA_SQL } from '../../src/db/schema.sql?raw';
