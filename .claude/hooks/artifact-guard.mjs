// PreToolUse 훅 (Bash/PowerShell): 공개 저장소에 빌드 산출물·비밀값이 커밋되는 것을 막는다.
// git commit 직전에 스테이징된(+ -a면 수정된) 파일 경로와 추가된 줄 내용을 검사한다.
import { execFileSync } from 'node:child_process';

const BLOCKED_PATHS = [
  [/(^|\/)(dist|build|\.dart_tool|node_modules|\.vercel)\//, '빌드 산출물/의존성 폴더'],
  [/\.(apk|aab|ipa)$/i, '앱 빌드 파일'],
  [/(^|\/)\.env(\.(?!example$)[^/]+)?$/, '.env 파일'],
  [/\.(jks|keystore|pem|p12|key)$/i, '키/인증서 파일'],
  [/(^|\/)key\.properties$/, 'Android 서명 설정'],
];

const SECRET_PATTERNS = [
  [/-----BEGIN [A-Z ]*PRIVATE KEY-----/, '개인키'],
  [/\bgh[pousr]_[A-Za-z0-9]{36,}\b/, 'GitHub 토큰'],
  [/\bAKIA[0-9A-Z]{16}\b/, 'AWS 액세스 키'],
  [/\bsk-[A-Za-z0-9_-]{20,}\b/, 'API 시크릿 키'],
];

function git(args, cwd) {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 50 * 1024 * 1024 });
  } catch {
    return null;
  }
}

let raw = '';
process.stdin.on('data', (c) => (raw += c));
process.stdin.on('end', () => {
  let input;
  try {
    input = JSON.parse(raw);
  } catch {
    return;
  }
  const cmd = String(input?.tool_input?.command ?? '');
  const cwd = input?.cwd || process.cwd();
  if (!/\bgit\s+(?:-C\s+\S+\s+)?commit\b/.test(cmd)) return;

  const all = /\scommit\b[^|;&]*\s(-a|--all|-am)\b/.test(cmd);
  const staged = git(['diff', '--cached', '--name-only'], cwd);
  if (staged === null) return; // git 저장소가 아니면 관여하지 않는다
  const files = new Set(staged.split('\n').filter(Boolean));
  if (all) (git(['diff', '--name-only'], cwd) ?? '').split('\n').filter(Boolean).forEach((f) => files.add(f));

  const problems = [];
  for (const f of files) {
    for (const [re, label] of BLOCKED_PATHS) if (re.test(f)) problems.push(`${f} (${label})`);
  }

  const diff = (git(['diff', '--cached', '-U0'], cwd) ?? '') + (all ? git(['diff', '-U0'], cwd) ?? '' : '');
  const added = diff.split('\n').filter((l) => l.startsWith('+') && !l.startsWith('+++'));
  for (const [re, label] of SECRET_PATTERNS) if (added.some((l) => re.test(l))) problems.push(`추가된 내용에 ${label} 의심 문자열`);

  if (problems.length) {
    process.stdout.write(
      JSON.stringify({
        hookSpecificOutput: {
          hookEventName: 'PreToolUse',
          permissionDecision: 'deny',
          permissionDecisionReason:
            '공개 저장소에 올리면 안 되는 항목이 커밋에 포함돼 있습니다:\n- ' +
            problems.join('\n- ') +
            '\n`git restore --staged <경로>`로 빼고 .gitignore에 추가하세요. 정말 필요한 파일이면 사용자에게 확인받으세요.',
        },
      }),
    );
  }
});
