import {
  copyFileSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  renameSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { transformSVG } from './export-brand.mjs';

const project = fileURLToPath(new URL('../', import.meta.url));
const sourceRoot = join(project, 'brand');
const destination = join(project, 'Sources/TideBar/Resources/Brand');
const resources = [
  ['menubar/TideBarTemplate.pdf', 'TideBarTemplate.pdf'],
  ['color/light.pdf', 'light.pdf'],
  ['color/dark.pdf', 'dark.pdf'],
];

export function syncBrandResources({ source = sourceRoot, target = destination } = {}) {
  mkdirSync(join(project, '.build'), { recursive: true });
  const stageRoot = mkdtempSync(join(project, '.build', 'brand-sync-'));
  const staged = join(stageRoot, 'Brand');
  mkdirSync(staged);

  try {
    for (const [relativeSource, relativeTarget] of resources) {
      const sourcePath = join(source, relativeSource);
      if (!existsSync(sourcePath)) throw new Error(`Missing generated asset: ${sourcePath}`);
      copyFileSync(sourcePath, join(staged, relativeTarget));
    }

    mkdirSync(resolve(target, '..'), { recursive: true });
    const backup = join(stageRoot, 'previous');
    if (existsSync(target)) renameSync(target, backup);
    try {
      renameSync(staged, target);
    } catch (error) {
      if (existsSync(backup)) renameSync(backup, target);
      throw error;
    }
    rmSync(backup, { recursive: true, force: true });
    console.log(`Synchronized ${resources.length} brand PDFs into ${target}.`);
  } finally {
    rmSync(stageRoot, { recursive: true, force: true });
  }
}

function syncIconAndWebsite() {
  const assets = join(sourceRoot, 'composer/AppIcon.icon/Assets');
  const web = join(project, 'website/public');
  const { themes } = JSON.parse(readFileSync(join(sourceRoot, 'sources/palettes.json'), 'utf8'));
  mkdirSync(assets, { recursive: true });
  for (const theme of ['light', 'dark']) {
    for (const layer of ['waves', 'orb']) {
      copyFileSync(join(sourceRoot, 'composer', theme, `${layer}.png`), join(assets, `${theme}-${layer}.png`));
    }
    const mark = transformSVG(join(sourceRoot, 'sources/menubar.svg'), { ...themes[theme], size: 18 });
    writeFileSync(join(web, `brand-${theme}.svg`), mark);
  }
  copyFileSync(join(web, 'brand-light.svg'), join(web, 'favicon.svg'));
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    syncBrandResources();
    syncIconAndWebsite();
  }
  catch (error) {
    console.error(`Brand resource sync failed: ${error.message}`);
    process.exitCode = 1;
  }
}
