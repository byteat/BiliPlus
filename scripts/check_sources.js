#!/usr/bin/env node
/**
 * 无 Swift 编译器环境下的静态自检：
 *  - 括号是否配对（先剥离字符串，再剥离注释）
 *  - 顶层类型是否有重名（忽略嵌套的 CodingKeys 等）
 *  - 所有 Swift 文件是否都进入 pbxproj
 */
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const SRC = path.join(ROOT, 'BiliPlus');

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(abs, out);
    else if (entry.name.endsWith('.swift')) out.push(abs);
  }
  return out;
}

function stripLiterals(code) {
  // 先处理字符串与字符字面量，避免 URL 中的 // 被当成注释
  const withoutStrings = code
    .replace(/"(?:\\.|[^"\\])*"/g, '""')
    .replace(/'(?:\\.|[^'\\])'/g, "''");
  return withoutStrings
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/\/\/[^\n]*/g, '');
}

function balance(code, file) {
  const src = stripLiterals(code);
  const pairs = { ')': '(', ']': '[', '}': '{' };
  const stack = [];
  let line = 1;
  for (const ch of src) {
    if (ch === '\n') line++;
    if (ch === '(' || ch === '[' || ch === '{') stack.push([ch, line]);
    if (ch === ')' || ch === ']' || ch === '}') {
      const top = stack.pop();
      if (!top || top[0] !== pairs[ch]) {
        console.error(`✗ ${path.relative(ROOT, file)}:${line} 括号不配对: ${ch}`);
        return false;
      }
    }
  }
  if (stack.length) {
    console.error(`✗ ${path.relative(ROOT, file)} 未闭合: ${stack.map(([c, l]) => `${c}@${l}`).join(', ')}`);
    return false;
  }
  return true;
}

/** 只取大括号深度为 0 的顶层类型声明 */
function topLevelTypes(code) {
  const src = stripLiterals(code);
  const names = [];
  let depth = 0;
  const re = /\b(?:final\s+)?(struct|enum|class|protocol)\s+([A-Z][A-Za-z0-9_]*)/g;
  let m;
  while ((m = re.exec(src))) {
    const before = src.slice(0, m.index);
    let d = 0;
    for (const ch of before) { if (ch === '{') d++; else if (ch === '}') d--; }
    if (d === 0) names.push(m[2]);
  }
  return names;
}

const files = walk(SRC);
const typeOwners = new Map();
let ok = true;

for (const file of files) {
  const code = fs.readFileSync(file, 'utf8');
  if (!balance(code, file)) ok = false;
  for (const name of topLevelTypes(code)) {
    if (typeOwners.has(name) && typeOwners.get(name) !== file) {
      console.error(`✗ 顶层类型重名: ${name} 同时出现在 ${typeOwners.get(name)} 和 ${file}`);
      ok = false;
    }
    typeOwners.set(name, file);
  }
}

const projectYml = path.join(ROOT, 'project.yml');
if (fs.existsSync(projectYml) && !fs.readFileSync(projectYml, 'utf8').includes('path: BiliPlus')) {
  console.error('✗ project.yml 没有包含 BiliPlus 源码目录');
  ok = false;
}
const pbxPath = path.join(ROOT, 'BiliPlus.xcodeproj', 'project.pbxproj');
if (fs.existsSync(pbxPath)) {
  const pbx = fs.readFileSync(pbxPath, 'utf8');
  // XcodeGen 生成 `path = Foo.swift;`（无引号），手写 pbxproj 则写 `path = "Views/Foo.swift";`
  const pbxPaths = new Set([...pbx.matchAll(/path = "?([^";]+)"?;/g)].map(m => m[1].trim()));
  for (const file of files) {
    const rel = path.relative(SRC, file).replace(/\\/g, '/');
    // XcodeGen 在 group 里表达目录层级，PBXFileReference 只写文件名；
    // 直接 hand-written 的 pbxproj 则写相对 BiliPlus/ 的路径。两者都接受。
    const base = path.basename(rel);
    if (!pbxPaths.has(rel) && !pbxPaths.has(base)) {
      console.error(`✗ pbxproj 缺少文件: ${rel}`);
      ok = false;
    }
  }
}

console.log(`检查 ${files.length} 个 Swift 文件，${typeOwners.size} 个顶层类型。`);
if (ok) console.log('✓ 静态检查通过（语法仍需 Xcode 编译验证）');
process.exit(ok ? 0 : 1);
