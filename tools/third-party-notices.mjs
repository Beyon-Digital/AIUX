// Preserve upstream license/copyright files and MPL sources in redistributed
// Rust binaries. MIT applies to AIUX's first-party code, not third-party code.
import { execFileSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
const metadata = process.argv[2] ? JSON.parse(readFileSync(process.argv[2])) : JSON.parse(execFileSync('cargo', ['metadata', '--locked', '--format-version', '1'], {encoding:'utf8'}));
const output = resolve('dist/third-party');
rmSync(output, {recursive:true,force:true}); mkdirSync(output, {recursive:true});
const entries=[];
for (const pkg of metadata.packages.filter(p => p.source)) {
  const source=dirname(pkg.manifest_path), name=`${pkg.name}-${pkg.version}`;
  const dest=resolve(output,name); mkdirSync(dest,{recursive:true});
  const notices=readdirSync(source).filter(n => /^(licen[cs]e|copying|notice)/i.test(n));
  for(const n of notices) cpSync(resolve(source,n),resolve(dest,n),{recursive:true});
  if(pkg.license_file && existsSync(resolve(source,pkg.license_file))) cpSync(resolve(source,pkg.license_file),resolve(dest,'LICENSE-FILE'),{recursive:true});
  // UniFFI is unmodified MPL-2.0. Include its complete published crate source,
  // preserving existing notices, so recipients need not rely on external URLs.
  if(pkg.license?.includes('MPL-2.0') || (!notices.length && !pkg.license_file)) cpSync(source,resolve(dest,'source'),{recursive:true});
  if(pkg.license?.includes('MPL-2.0')) cpSync('tools/licenses/MPL-2.0.txt',resolve(dest,'LICENSE-MPL-2.0'));
  entries.push({name:pkg.name,version:pkg.version,license:pkg.license,source:`https://crates.io/api/v1/crates/${pkg.name}/${pkg.version}/download`});
}
// Non-Cargo components: vendored or generated into AIUX sources, or required by
// the element libraries. Texts live in tools/licenses so jobs without a JS or
// Gradle install can still emit them. Versions follow the declaring manifests.
const web=JSON.parse(readFileSync('renderers/web/package.json')).dependencies;
const lucideStatic=JSON.parse(readFileSync('package.json')).devDependencies['lucide-static'];
const markdown=readFileSync('renderers/compose-elements/build.gradle.kts','utf8').match(/org\.jetbrains:markdown:([^"]+)/)[1];
const components=[
  {name:'lucide',version:lucideStatic,license:'ISC',source:'https://github.com/lucide-icons/lucide',web:true,files:{LICENSE:'lucide.txt'}},
  {name:'shadcn',version:web['@shadcn/react'],license:'MIT',source:'https://github.com/shadcn-ui/ui',web:true,files:{LICENSE:'shadcn.txt'}},
  {name:'streamdown',version:web.streamdown,license:'Apache-2.0',source:'https://github.com/vercel/streamdown',web:true,files:{LICENSE:'Apache-2.0.txt',NOTICE:'streamdown-NOTICE.txt'}},
  {name:'shiki',version:web.shiki,license:'MIT',source:'https://github.com/shikijs/shiki',web:true,files:{LICENSE:'shiki.txt'}},
  {name:'org.jetbrains-markdown',version:markdown,license:'Apache-2.0',source:'https://github.com/JetBrains/markdown',web:false,files:{LICENSE:'Apache-2.0.txt'}},
];
const copyComponent=(component,root)=>{
  const dest=resolve(root,component.name); mkdirSync(dest,{recursive:true});
  for(const [to,from] of Object.entries(component.files)) cpSync(`tools/licenses/${from}`,resolve(dest,to));
};
const record=({name,version,license,source})=>({name,version,license,source});
for(const component of components) copyComponent(component,output);
entries.push(...components.map(record));
writeFileSync(resolve(output,'manifest.json'),JSON.stringify(entries,null,2)+'\n');
writeFileSync(resolve(output,'README.md'),'# Third-party software\n\nAIUX first-party code is MIT. Upstream code retains the licenses in manifest.json and per-crate directories. Sources for unmodified MPL-2.0 UniFFI and crates without separate root license files are included in source/ subdirectories; exact source archive URLs are recorded in manifest.json. Other upstream license and copyright notices are copied unchanged. Lucide, shadcn, Streamdown, Shiki and JetBrains Markdown used by the element libraries are listed in manifest.json with their license texts.\n');
for(const dir of ['bindings/wasm/js','bridges/expo']) {rmSync(`${dir}/LICENSES`,{recursive:true,force:true});cpSync(output,`${dir}/LICENSES`,{recursive:true});}
// The web package ships no Rust, so it carries only the components it uses.
const webNotices=resolve('renderers/web/LICENSES');
rmSync(webNotices,{recursive:true,force:true}); mkdirSync(webNotices,{recursive:true});
const webComponents=components.filter(c=>c.web);
for(const component of webComponents) copyComponent(component,webNotices);
writeFileSync(resolve(webNotices,'manifest.json'),JSON.stringify(webComponents.map(record),null,2)+'\n');
execFileSync('tar',['-czf','dist/aiux-third-party.tar.gz','-C','dist','third-party']);
console.log(`Preserved notices for ${entries.length-components.length} third-party crates, including MPL source, and ${components.length} other components`);
