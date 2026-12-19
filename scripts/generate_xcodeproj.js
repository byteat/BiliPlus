#!/usr/bin/env node
/**
 * 生成 BiliGlass.xcodeproj/project.pbxproj
 * 新增 Swift 文件后重新运行 `node scripts/generate_xcodeproj.js` 即可。
 * 生成的工程面向 iOS 26 / Xcode 26，无需任何第三方依赖。
 */
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const SRC = path.join(ROOT, 'BiliGlass');
const OUT = path.join(ROOT, 'BiliGlass.xcodeproj');
const counters = {};

function oid(prefix) {
  counters[prefix] = (counters[prefix] || 0) + 1;
  return prefix + counters[prefix].toString(16).padStart(23, '0');
}

const fileRefs = [];      // { id, name, path }
const buildFiles = [];    // { id, fileRef, name }
const groups = [];        // { id, name, path, children }
const resources = [];     // fileRef ids

const assetsRef = oid('9');
fileRefs.push({ id: assetsRef, name: 'Assets.xcassets', path: 'Assets.xcassets' });
resources.push(assetsRef);

function buildGroup(absDir, relDir, name) {
  const entries = fs.readdirSync(absDir, { withFileTypes: true })
    .sort((a, b) => Number(b.isDirectory()) - Number(a.isDirectory()) || a.name.localeCompare(b.name));

  const children = [];
  for (const entry of entries) {
    const abs = path.join(absDir, entry.name);
    const rel = relDir ? `${relDir}/${entry.name}` : entry.name;
    if (entry.isDirectory()) {
      if (entry.name.endsWith('.xcassets')) continue;
      children.push(buildGroup(abs, rel, entry.name));
      continue;
    }
    if (!entry.name.endsWith('.swift')) continue;
    const ref = oid('1');
    const build = oid('2');
    fileRefs.push({ id: ref, name: entry.name, path: rel });
    buildFiles.push({ id: build, fileRef: ref, name: entry.name });
    children.push(ref);
  }
  if (relDir === '') children.unshift(assetsRef);

  const groupId = oid('3');
  groups.push({ id: groupId, name, path: relDir ? name : 'BiliGlass', children });
  return groupId;
}

const rootGroup = buildGroup(SRC, '', 'BiliGlass');
const productsGroup = oid('3');
const mainGroup = oid('3');
const productRef = oid('9');
const targetId = oid('5');
const projectId = oid('6');
const projectCfgList = oid('8');
const targetCfgList = oid('8');
const sourcesPhase = oid('4');
const frameworksPhase = oid('4');
const resourcesPhase = oid('4');

groups.push({ id: productsGroup, name: 'Products', path: null, children: [productRef] });
groups.push({ id: mainGroup, name: null, path: null, children: [rootGroup, productsGroup] });

const configs = [];
function config(name, isDebug, isTarget) {
  const id = oid('7');
  const common = {
    ALWAYS_SEARCH_USER_PATHS: 'NO',
    CLANG_ENABLE_MODULES: 'YES',
    CLANG_ENABLE_OBJC_ARC: 'YES',
    COPY_PHASE_STRIP: 'NO',
    ENABLE_STRICT_OBJC_MSGSEND: 'YES',
    GCC_C_LANGUAGE_STANDARD: 'gnu17',
    GCC_NO_COMMON_BLOCKS: 'YES',
    IPHONEOS_DEPLOYMENT_TARGET: '26.0',
    SDKROOT: 'iphoneos',
    SWIFT_STRICT_CONCURRENCY: 'minimal',
    SWIFT_VERSION: '5.0',
  };
  const debug = isDebug
    ? {
        DEBUG_INFORMATION_FORMAT: 'dwarf',
        ENABLE_TESTABILITY: 'YES',
        GCC_OPTIMIZATION_LEVEL: '0',
        GCC_PREPROCESSOR_DEFINITIONS: '( DEBUG=1, )',
        MT_ENABLE_OPENMP: 'NO',
        ONLY_ACTIVE_ARCH: 'YES',
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: 'DEBUG',
        SWIFT_OPTIMIZATION_LEVEL: '"-Onone"',
      }
    : {
        DEBUG_INFORMATION_FORMAT: '"dwarf-with-dsym"',
        ENABLE_NS_ASSERTIONS: 'NO',
        SWIFT_COMPILATION_MODE: 'wholemodule',
        VALIDATE_PRODUCT: 'YES',
      };
  const target = isTarget
    ? {
        ASSETCATALOG_COMPILER_APPICON_NAME: 'AppIcon',
        ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME: 'AccentColor',
        CODE_SIGN_STYLE: 'Automatic',
        CURRENT_PROJECT_VERSION: '1',
        GENERATE_INFOPLIST_FILE: 'YES',
        'INFOPLIST_KEY_CFBundleDisplayName': '"玻璃B站"',
        INFOPLIST_KEY_UIApplicationSceneManifest_Generation: 'YES',
        INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents: 'YES',
        INFOPLIST_KEY_UILaunchScreen_Generation: 'YES',
        INFOPLIST_KEY_UILocalizationDevelopmentLanguage: '"zh-Hans"',
        INFOPLIST_KEY_UIBackgroundModes: '( audio )',
        INFOPLIST_KEY_UISupportedInterfaceOrientations: 'UIInterfaceOrientationPortrait',
        LD_RUNPATH_SEARCH_PATHS: '( "$(inherited)", "@executable_path/Frameworks" )',
        MARKETING_VERSION: '1.0',
        PRODUCT_BUNDLE_IDENTIFIER: 'com.example.biliglass',
        PRODUCT_NAME: '"$(TARGET_NAME)"',
        SUPPORTED_PLATFORMS: '"iphoneos iphonesimulator"',
        SWIFT_EMIT_LOC_STRINGS: 'YES',
        TARGETED_DEVICE_FAMILY: '"1,2"',
      }
    : {};
  const settings = { ...common, ...debug, ...target };
  configs.push({ id, name, settings });
  return id;
}

const projDebug = config('Debug', true, false);
const projRelease = config('Release', false, false);
const targetDebug = config('Debug', true, true);
const targetRelease = config('Release', false, true);

const section = (title, lines) =>
  `\n/* Begin ${title} section */\n${lines.join('\n')}\n/* End ${title} section */\n`;

const pbx = `// !$*UTF8*$!
{
\tarchiveVersion = 1;
\tclasses = {
\t};
\tobjectVersion = 77;
\tobjects = {
${section('PBXBuildFile', buildFiles.map((f) => `\t\t${f.id} /* ${f.name} in Sources */ = {isa = PBXBuildFile; fileRef = ${f.fileRef} /* ${f.name} */; };`))}

${section('PBXFileReference', [
  `\t\t${productRef} /* BiliGlass.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = BiliGlass.app; sourceTree = BUILT_PRODUCTS_DIR; };`,
  ...fileRefs.map((f) => {
    const type = f.name.endsWith('.xcassets') ? 'folder.assetcatalog' : 'sourcecode.swift';
    return `\t\t${f.id} /* ${f.name} */ = {isa = PBXFileReference; lastKnownFileType = ${type}; path = "${f.path}"; sourceTree = "<group>"; };`;
  }),
])}

${section('PBXFrameworksBuildPhase', [
  `\t\t${frameworksPhase} /* Frameworks */ = {`,
  '\t\t\tisa = PBXFrameworksBuildPhase;',
  '\t\t\tbuildActionMask = 2147483647;',
  '\t\t\tfiles = (',
  '\t\t\t);',
  '\t\t\trunOnlyForDeploymentPostprocessing = 0;',
  '\t\t};',
])}

${section('PBXGroup', groups.flatMap((g) => [
  `\t\t${g.id}${g.name ? ` /* ${g.name} */` : ''} = {`,
  '\t\t\tisa = PBXGroup;',
  `\t\t\tchildren = (${g.children.map((c) => `\n\t\t\t\t${c},`).join('')}\n\t\t\t);`,
  g.path ? `\t\t\tpath = "${g.path}";` : null,
  '\t\t\tsourceTree = "<group>";',
  '\t\t};',
].filter(Boolean)))}

${section('PBXNativeTarget', [
  `\t\t${targetId} /* BiliGlass */ = {`,
  '\t\t\tisa = PBXNativeTarget;',
  `\t\t\tbuildConfigurationList = ${targetCfgList} /* Build configuration list for PBXNativeTarget "BiliGlass" */;`,
  `\t\t\tbuildPhases = (`,
  `\t\t\t\t${sourcesPhase} /* Sources */,`,
  `\t\t\t\t${frameworksPhase} /* Frameworks */,`,
  `\t\t\t\t${resourcesPhase} /* Resources */,`,
  '\t\t\t);',
  '\t\t\tbuildRules = (',
  '\t\t\t);',
  '\t\t\tdependencies = (',
  '\t\t\t);',
  '\t\t\tname = BiliGlass;',
  '\t\t\tproductName = BiliGlass;',
  `\t\t\tproductReference = ${productRef} /* BiliGlass.app */;`,
  '\t\t\tproductType = "com.apple.product-type.application";',
  '\t\t};',
])}

${section('PBXProject', [
  `\t\t${projectId} /* Project object */ = {`,
  '\t\t\tisa = PBXProject;',
  '\t\t\tattributes = {',
  '\t\t\t\tBuildIndependentTargetsInParallel = 1;',
  '\t\t\t\tLastSwiftUpdateCheck = 2600;',
  '\t\t\t\tLastUpgradeCheck = 2600;',
  `\t\t\t\tTargetAttributes = { ${targetId} = { CreatedOnToolsVersion = 26.0; }; };`,
  '\t\t\t};',
  `\t\t\tbuildConfigurationList = ${projectCfgList} /* Build configuration list for PBXProject "BiliGlass" */;`,
  '\t\t\tcompatibilityVersion = "Xcode 16.0";',
  '\t\t\tdevelopmentRegion = "zh-Hans";',
  '\t\t\thasScannedForEncodings = 0;',
  '\t\t\tknownRegions = ( "en", "Base", "zh-Hans" );',
  `\t\t\tmainGroup = ${mainGroup};`,
  `\t\t\tproductRefGroup = ${productsGroup} /* Products */;`,
  '\t\t\tprojectDirPath = "";',
  '\t\t\tprojectRoot = "";',
  '\t\t\ttargets = (',
  `\t\t\t\t${targetId} /* BiliGlass */,`,
  '\t\t\t);',
  '\t\t};',
])}

${section('PBXResourcesBuildPhase', [
  `\t\t${resourcesPhase} /* Resources */ = {`,
  '\t\t\tisa = PBXResourcesBuildPhase;',
  '\t\t\tbuildActionMask = 2147483647;',
  `\t\t\tfiles = (${resources.map((r) => `\n\t\t\t\t${r} /* Assets.xcassets in Resources */,`).join('')}\n\t\t\t);`,
  '\t\t\trunOnlyForDeploymentPostprocessing = 0;',
  '\t\t};',
])}

${section('PBXSourcesBuildPhase', [
  `\t\t${sourcesPhase} /* Sources */ = {`,
  '\t\t\tisa = PBXSourcesBuildPhase;',
  '\t\t\tbuildActionMask = 2147483647;',
  `\t\t\tfiles = (${buildFiles.map((f) => `\n\t\t\t\t${f.id} /* ${f.name} in Sources */,`).join('')}\n\t\t\t);`,
  '\t\t\trunOnlyForDeploymentPostprocessing = 0;',
  '\t\t};',
])}

${section('XCBuildConfiguration', configs.flatMap((c) => [
  `\t\t${c.id} /* ${c.name} */ = {`,
  '\t\t\tisa = XCBuildConfiguration;',
  '\t\t\tbuildSettings = {',
  ...Object.entries(c.settings).map(([k, v]) => `\t\t\t\t${k} = ${v};`),
  '\t\t\t};',
  `\t\t\tname = ${c.name};`,
  '\t\t};',
]))}

${section('XCConfigurationList', [
  `\t\t${projectCfgList} /* Build configuration list for PBXProject "BiliGlass" */ = {`,
  '\t\t\tisa = XCConfigurationList;',
  `\t\t\tbuildConfigurations = ( ${projDebug} /* Debug */, ${projRelease} /* Release */, );`,
  '\t\t\tdefaultConfigurationIsVisible = 0;',
  '\t\t\tdefaultConfigurationName = Release;',
  '\t\t};',
  `\t\t${targetCfgList} /* Build configuration list for PBXNativeTarget "BiliGlass" */ = {`,
  '\t\t\tisa = XCConfigurationList;',
  `\t\t\tbuildConfigurations = ( ${targetDebug} /* Debug */, ${targetRelease} /* Release */, );`,
  '\t\t\tdefaultConfigurationIsVisible = 0;',
  '\t\t\tdefaultConfigurationName = Release;',
  '\t\t};',
])}
\t};
\trootObject = ${projectId} /* Project object */;
}
`;

fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, 'project.pbxproj'), pbx);
console.log(`Generated ${path.relative(ROOT, path.join(OUT, 'project.pbxproj'))} with ${buildFiles.length} Swift files.`);
