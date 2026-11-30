// Assemble native CI artifacts without compiling Rust on the operator's host.
// Usage: node tools/stage-native.mjs <apple-artifacts> <android-artifacts>
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync } from 'node:fs';
import { basename, resolve } from 'node:path';
import { execFileSync } from 'node:child_process';
const [apple, android] = process.argv.slice(2).map(p => resolve(p));
if (!apple || !android) throw new Error('Expected Apple and Android artifact directories');
const ios = 'bridges/expo/ios/vendor';
rmSync(ios, { recursive: true, force: true });
mkdirSync(`${ios}/staged/AIUXCore`, { recursive: true });
// The Expo package takes the dynamic frameworks; the static AIUXCore.xcframework.zip
// would put the Rust unwinding routine into the app binary and break its link.
execFileSync('unzip', ['-q', `${apple}/AIUXCoreFFI.xcframework.zip`, '-d', ios]);
execFileSync('tar', ['-xzf', `${apple}/aiux-swift-bindings.tar.gz`, '-C', ios]);
cpSync(`${ios}/Sources/AIUXCore/AIUXCore.swift`, `${ios}/staged/AIUXCore/AIUXCore.swift`);
rmSync(`${ios}/Sources`, { recursive: true });
rmSync(`${ios}/Package.swift`, { force: true });
for (const target of ['AIUXElements', 'AIUXSwiftUI']) {
  cpSync(`renderers/swiftui/Sources/${target}`, `${ios}/staged/${target}`, { recursive: true });
}
// The pod compiles everything as one Swift module, which rejects repeated file names.
const seen = new Map();
for (const dir of ['bridges/expo/ios/Sources', `${ios}/staged`]) {
  for (const file of readdirSync(dir, { recursive: true }).filter(f => f.endsWith('.swift'))) {
    const name = basename(file);
    if (seen.has(name)) throw new Error(`Duplicate Swift file name in pod: ${seen.get(name)} and ${dir}/${file}`);
    seen.set(name, `${dir}/${file}`);
  }
}
const dest = 'bridges/expo/android/vendor';
rmSync(dest, { recursive: true, force: true });
mkdirSync(dest, { recursive: true });
execFileSync('tar', ['-xzf', `${android}/aiux-android-maven.tar.gz`, '-C', dest]);
const { version } = JSON.parse(readFileSync('package.json'));
for (const artifact of ['bindings', 'compose', 'elements']) {
  const pom = `${dest}/maven/in/beyondigital/aiux/${artifact}/${version}/${artifact}-${version}.pom`;
  if (!existsSync(pom)) throw new Error(`Android Maven artifact missing: ${pom}`);
}
console.log('Expo now contains Swift bindings, elements, renderer, XCFramework and Android Maven artifacts');
