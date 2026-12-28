// Bundles the viewer into one file that works offline: ../Support/DiffViewer.
import { build } from 'esbuild';
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';

const out = '../Support/DiffViewer';
// Grammars of all 300 languages take 9 MB. Files in the others show without the colours of code.
const languages = new Set(`astro bash c cpp csharp css dart diff docker dotenv elixir go graphql haml hcl html html-derivative
  ini java javascript json json5 jsonc jsonl jsx kotlin less lua make markdown markdown-inline mdx nginx objective-c perl php
  postcss powershell prisma proto python r regex ruby rust sass scala scss shellscript shellsession sql svelte swift terraform
  toml tsx typescript vue vue-directives vue-interpolations vue-sfc-style-variable-injection xml yaml zig glsl cmake
  cpp-macro regexp jinja jinja-html`.split(/\s+/));

const reduce = {
  name: 'reduce',
  setup({ onLoad }) {
    onLoad({ filter: /@shikijs\/langs\/dist\/[^/]+\.mjs$/ }, ({ path }) => {
      const name = basename(path, '.mjs');
      if (languages.has(name)) return;
      // Some files only give another name to a language.
      if (/^export \{ default \} from/m.test(readFileSync(path, 'utf8'))) return;
      return { contents: `export default [${JSON.stringify({ name, scopeName: `none.${name}`, patterns: [] })}]` };
    });
    onLoad({ filter: /@shikijs\/themes\/dist\/[^/]+\.mjs$/ }, () => ({ contents: 'export default {}' }));
    // Other highlighters, which the viewer does not choose.
    onLoad({ filter: /wasm-inlined\.mjs$|highlights\.wasm\.mjs$/ }, () => ({ contents: 'export default null; export const wasmBinary = null' }));
  },
};

mkdirSync(out, { recursive: true });
const { metafile } = await build({
  entryPoints: ['viewer.js'], bundle: true, minify: true, format: 'iife', target: 'safari18',
  legalComments: 'none', charset: 'utf8', outfile: join(out, 'viewer.js'), metafile: true, plugins: [reduce],
});

// The licences of everything in the bundle.
const packages = new Set();
for (const input of Object.keys(metafile.inputs)) {
  const match = input.match(/^(.*node_modules\/(?:@[^/]+\/)?[^/]+)\//);
  if (match && existsSync(join(match[1], 'package.json'))) packages.add(match[1]);
}
const texts = [...packages].sort().map((folder) => {
  const { name, version, license } = JSON.parse(readFileSync(join(folder, 'package.json'), 'utf8'));
  const files = readdirSync(folder).filter((file) => /^(licen[cs]e|notice)/i.test(file)).sort();
  return [`${name} ${version} (${license})`, ...files.map((file) => readFileSync(join(folder, file), 'utf8').trim())].join('\n\n');
});
writeFileSync(join(out, 'LICENSES.txt'), `${texts.join(`\n\n${'-'.repeat(72)}\n\n`)}\n`);
